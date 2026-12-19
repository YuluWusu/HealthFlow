"""Fetch fixed model and data versions. Run from the project root."""
from hashlib import file_digest
from pathlib import Path

import requests

CACHE = Path('build/vntrain')
REV = '1f2345a2a582ab0a6fb41937e6f678d1aec1678d'
DATASET = 'jeandeanny/30vn-food-clean'


def digest(path):
    with path.open('rb') as stream:
        return file_digest(stream, 'sha256').hexdigest()


def fetch(url, name, checksum):
    dest = CACHE / name
    if dest.exists() and digest(dest) == checksum:
        return
    part = dest.with_suffix(dest.suffix + '.part')
    with requests.get(url, stream=True, timeout=120) as response:
        response.raise_for_status()
        with part.open('wb') as output:
            for chunk in response.iter_content(524288):
                output.write(chunk)
    if digest(part) != checksum:
        raise ValueError(f'Checksum mismatch: {name}')
    part.replace(dest)


if __name__ == '__main__':
    CACHE.mkdir(parents=True, exist_ok=True)
    fetch('https://storage.googleapis.com/mediapipe-models/image_classifier/'
          'efficientnet_lite0/float32/1/efficientnet_lite0.tflite', 'lite0.tflite',
          '6c7ab0a6e5dcbf38a8c33b960996a55a3b4300b36a018c4545801de3a3c8bde0')
    info = requests.get(f'https://huggingface.co/api/datasets/{DATASET}/revision/{REV}?blobs=true',
                        timeout=60)
    info.raise_for_status()
    for item in info.json()['siblings']:
        path = item['rfilename']
        name = Path(path).name
        if name.startswith(('train-', 'test-')) and name.endswith('.parquet'):
            fetch(f'https://huggingface.co/datasets/{DATASET}/resolve/{REV}/{path}',
                  name, item['lfs']['sha256'])
