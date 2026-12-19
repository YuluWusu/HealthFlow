"""Train only EfficientNet-Lite0's linear head. Run from the project root."""
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
from pathlib import Path
import hashlib
import json
import threading
import time
import zipfile

import ai_edge_litert.schema_py_generated as schema
from ai_edge_litert.interpreter import Interpreter
import flatbuffers
import numpy as np
from PIL import Image, ImageOps
import pyarrow.parquet as pq

CACHE = Path('build/vntrain')
OUTPUT = Path('assets/models')
BASE = CACHE / 'lite0.tflite'
LABELS = (OUTPUT / 'vn_dishes.txt').read_text(encoding='utf-8').strip().splitlines()
assert len(LABELS) == 30
local = threading.local()


def model():
    return schema.ModelT.InitFromObj(schema.Model.GetRootAsModel(BASE.read_bytes(), 0))


def pack(m):
    builder = flatbuffers.Builder(20_000_000)
    builder.Finish(m.Pack(builder), file_identifier=b'TFL3')
    return bytes(builder.Output())


def backbone():
    m = model()
    graph = m.subgraphs[0]
    assert list(graph.operators[-2].inputs) == [161, 18, 1]
    graph.outputs = np.array([161], dtype=np.int32)
    graph.operators = graph.operators[:-2]
    return pack(m)


def make_interpreter(data):
    local.net = Interpreter(model_content=data, num_threads=1)
    local.net.allocate_tensors()


def pixels(raw):
    with Image.open(BytesIO(raw)) as img:
        img.draft('RGB', (256, 256))
        img = ImageOps.exif_transpose(img).convert('RGB')
        img = img.resize((224, 224), Image.Resampling.BILINEAR)
        # Use the normalization units in the original TFLite metadata.
        return (np.asarray(img, dtype=np.float32)[None] - 127) / 128


def embed(raw):
    try:
        x = pixels(raw)
    except (OSError, ValueError, Image.DecompressionBombError):
        return None
    local.net.set_tensor(0, x)
    local.net.invoke()
    return local.net.get_tensor(161)[0]


def extract(path, pool):
    xs, ys = [], []
    for batch in pq.ParquetFile(path).iter_batches(batch_size=64):
        images = batch.column('image').field('bytes').to_pylist()
        labels = batch.column('label').to_pylist()
        for x, y in zip(pool.map(embed, images), labels):
            if x is not None:
                xs.append(x)
                ys.append(y)
    print(path.name, len(xs), min(ys), max(ys), flush=True)
    np.savez(path.with_suffix('.npz'), x=np.stack(xs), y=ys)


def dataset(split):
    shards = [np.load(f) for f in sorted(CACHE.glob(split+'-*.npz'))]
    return tuple(np.concatenate([part[k] for part in shards]) for k in ('x', 'y'))


def fit(x, y):
    from sklearn.model_selection import train_test_split
    from sklearn.linear_model import LogisticRegression
    from scipy.special import log_softmax
    from scipy.optimize import minimize_scalar
    from threadpoolctl import threadpool_limits

    # Keep a stratified 10% of training images separate for temperature scaling.
    train, cal = train_test_split(np.arange(len(y)), test_size=0.1, stratify=y, random_state=42)
    clf = LogisticRegression(C=0.08, solver='lbfgs', max_iter=350, tol=1e-5)
    with threadpool_limits(limits=4):
        clf.fit(x[train], y[train])
        assert np.array_equal(clf.classes_, np.arange(30))
        logits = clf.decision_function(x[cal])
        def loss(temp):
            return -log_softmax(logits / temp, axis=1)[np.arange(len(cal)), y[cal]].mean()
        temp = minimize_scalar(loss, method='bounded', bounds=(0.25, 4)).x
    print('Train',len(train),'calibrate',len(cal),'temperature',temp,flush=True)
    return (clf.coef_/temp).astype('float32'), (clf.intercept_/temp).astype('float32')


def export(weights, bias):
    m = model()
    g = m.subgraphs[0]
    # Keep all original operators, RGB metadata, normalization and softmax.
    for idx, array in [(18, weights), (1, bias)]:
        t = g.tensors[idx]
        t.shape = np.array(array.shape, dtype=np.int32)
        m.buffers[t.buffer].data = np.frombuffer(array.tobytes(), dtype=np.uint8)
    for idx in [162, 163]:
        g.tensors[idx].shape = np.array([1, len(LABELS)], dtype=np.int32)
    m.description = b'HealthFlow Vietnamese dishes / EfficientNet-Lite0 (linear probe)'
    meta = m.buffers[m.metadata[0].buffer]
    data = meta.data.tobytes()
    for old, new in [
        (b'Probabilities of the 1000 labels respectively.', b'Probabilities of the 30 Vietnamese dishes.'),
        (b'Identify the most prominent object in the image from a set of 1,000 categories such as trees, animals, food, vehicles, person etc.', b'Identify a single Vietnamese dish from the 30VNFoods classes.'),
    ]:
        assert old in data and len(new) <= len(old)
        data = data.replace(old, new.ljust(len(old)))
    meta.data = np.frombuffer(data, dtype=np.uint8)
    dest = OUTPUT / 'vn_food_lite0_v1.tflite'
    dest.write_bytes(pack(m))
    with zipfile.ZipFile(dest,'a') as z:
        tag = zipfile.ZipInfo('labels_without_background.txt')
        z.writestr(tag, '\n'.join(LABELS)+'\n')
    return dest


def evaluate(dest, weights, bias):
    from scipy.special import softmax
    from sklearn.metrics import top_k_accuracy_score
    x, y = dataset('test')
    scores = softmax(x @ weights.T + bias,axis=1)
    metrics = dict(samples=len(y), top1=float((scores.argmax(1)==y).mean()),
                   top3=top_k_accuracy_score(y,scores,k=3),
                   sha256=hashlib.sha256(dest.read_bytes()).hexdigest())
    # Check the actual exported file on real images, including label order.
    net = Interpreter(model_path=str(dest),num_threads=2)
    net.allocate_tensors()
    assert list(net.get_output_details()[0]['shape']) == [1,30]
    start = 0
    for shard in sorted(CACHE.glob('test-*.parquet')):
        batch = next(pq.ParquetFile(shard).iter_batches(batch_size=16))
        for i,img in enumerate(batch.column('image').field('bytes').to_pylist()):
            net.set_tensor(0,pixels(img))
            net.invoke()
            np.testing.assert_allclose(net.get_tensor(163)[0],scores[start+i],atol=0.0001)
        start += len(np.load(shard.with_suffix('.npz'))['y'])
    print(metrics)
    (CACHE/'metrics.json').write_text(json.dumps(metrics,indent=2))


if __name__ == '__main__':
    pending = [CACHE/f'{split}-{i:05d}-of-{n:05d}.parquet'
               for split,n in [('train',7),('test',2)] for i in range(n)]
    deadline = time.monotonic()+2400
    with ThreadPoolExecutor(max_workers=4,initializer=make_interpreter,initargs=(backbone(),)) as pool:
        while pending:
            if time.monotonic() > deadline:
                raise TimeoutError(pending)
            for shard in pending.copy():
                if shard.with_suffix('.npz').exists():
                    pending.remove(shard)
                elif shard.exists():
                    print('Extracting', shard,flush=True)
                    extract(shard,pool)
                    pending.remove(shard)
            if pending:
                time.sleep(2)
    w,b = fit(*dataset('train'))
    evaluate(export(w,b),w,b)
