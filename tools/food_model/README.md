# Nhận diện 30 món Việt trên điện thoại

HealthFlow dùng [EfficientNet-Lite0 float32 của Google](https://storage.googleapis.com/mediapipe-models/image_classifier/efficientnet_lite0/float32/1/efficientnet_lite0.tflite) với lớp phân loại mới. Ảnh RGB 224 × 224 được chuẩn hóa theo metadata (giá trị điểm ảnh trừ 127 rồi chia 128). ML Kit đọc mô hình cục bộ trên Android và iOS. Ảnh không cần gửi lên máy chủ để nhận diện.

Nguồn dữ liệu là [30vn-food-clean](https://huggingface.co/datasets/jeandeanny/30vn-food-clean/tree/1f2345a2a582ab0a6fb41937e6f678d1aec1678d), bản lọc trùng của *30VNFoods: A Dataset for Vietnamese Foods Recognition*, COMNETSAT 2021. Xem LICENSE-dataset.txt và LICENSE-base.txt.

## Bản v1

Giữ cố định bộ trích đặc trưng 1.280 chiều. Huấn luyện hồi quy logistic đa lớp trên 15.545 ảnh, hiệu chỉnh nhiệt độ trên 1.728 ảnh khác. Bộ tối ưu L-BFGS dừng ở giới hạn 350 vòng trước khi đạt ngưỡng hội tụ. Trên 3.699 ảnh test riêng, tỷ lệ đúng ở vị trí đầu là 73,64% và trong ba gợi ý là 89,65%. Các số này dùng đặc trưng đã lưu. Script so sánh thêm phân phối đầu ra của tệp TFLite trên 32 ảnh với kết quả tính từ đặc trưng, sai số tuyệt đối cho phép 0,0001.

Mô hình giả định một món chính trong ảnh. Ảnh nhiều món hoặc ngoài 30 nhóm vẫn có thể nhận gợi ý sai. Khi điểm cao nhất đạt 0,55 và hơn điểm thứ hai ít nhất 0,15, app điền trước từ khóa. Người dùng chọn món và khẩu phần trước khi ghi nhật ký. Mô hình không ước lượng khối lượng hoặc giá trị dinh dưỡng từ ảnh.

SHA-256 của vn_food_lite0_v1.tflite là 491aaa6e0b280ba348571d3071b848e40c34aa733a928d5323a55a5f0cb83b9a.

## Huấn luyện lại

Chạy từ thư mục gốc trong môi trường Python 3.11 riêng. Dữ liệu tải về và đặc trưng lưu trong build/vntrain, cần khoảng 5 GB. App chỉ dùng các tệp trong assets/models.

    python -m pip install requests ai-edge-litert==2.5.0 pyarrow==26.0.1 flatbuffers==26.12.11 numpy==2.4.0 scikit-learn==1.8.0 pillow==12.1.0
    python tools/food_model/prepare.py
    python tools/food_model/train.py
    flutter test test/vietnamese_food_classifier_test.dart

Giữ đúng thứ tự lớp của vn_dishes.txt. Dùng thư mục cache mới nếu đổi dữ liệu hoặc bộ trích đặc trưng. Khi phát hành mô hình mới, đổi tên phiên bản trong train.py và VietnameseFoodClassifier để thay tệp đã lưu trên thiết bị, cập nhật modelBytes nếu kích thước thay đổi và kiểm tra lại metrics.json trong thư mục cache.
