# HealthFlow — Health Knowledge Source-to-Claim Audit Report

- Audit date: `2026-12-19`
- Knowledge base version: `2.0-draft` (`assets/health/health_knowledge.json`)
- Rule set version: `1.1-draft` (`assets/health/health_rules.json`)
- Source registry: `assets/health/health_sources.json`
- Clinical review status: **NOT clinically validated — qualified medical review required before production clinical claims.**

## 1–6. Summary Counts

| Metric | Count |
|---|---:|
| Existing knowledge chunks (baseline `ssiic-2026`) | 10 |
| Newly added knowledge chunks | 36 |
| Final knowledge chunk count | 46 |
| Existing rules reviewed | 32 |
| Rules modified (thresholds/order/strategy) | 0 |
| Rules unchanged after verification | 32 |
| Registered sources | 20 (13 existing + 7 added) |

### Chunk Distribution by Application Metric

| Metric | Chunks |
|---|---:|
| `bmi` | 5 |
| `weight` | 2 |
| `blood_pressure` | 9 |
| `blood_glucose` | 9 |
| `heart_rate` | 6 |
| `sleep` | 7 |
| `steps` | 8 |

## 7. Source Distribution Across Five Requested Organizations

| Organization | Registered Sources | Knowledge Chunks |
|---|---:|---:|
| Bộ Y tế | 4 | 5 |
| WHO | 5 | 13 |
| American Diabetes Association | 2 | 6 |
| American Heart Association | 4 | 9 |
| CDC | 5 | 13 |

## 8–9. Complete Source Document Register & Sections Used

| Source ID | Organization | Document Title | Doc No. | Pub Date | Status | Direct URL | Sections Used |
|---|---|---|---|---|---|---|---|
| `BYT-06` | Bộ Y tế | Quyết định 1983/QĐ-BYT – Hướng dẫn kiểm soát yếu tố nguy cơ, người có yếu tố nguy cơ, người mắc bệnh không lây nhiễm tại cộng đồng | Quyết định 1983/QĐ-BYT | 2026-07-01 | `verified_secondary_republication_needs_official_pdf` | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-1983-QD-BYT-2026-Huong-dan-kiem-soat-nguoi-mac-benh-khong-lay-nhiem-tai-cong-dong-713082.aspx | Phần 1, mục kiểm soát cân nặng; Phụ lục 1, Bước 6; Phụ lục 2, bảng vận động; Phụ lục 1, Bước 6; Phụ lục 2, bảng vận động |
| `BYT-01` | Bộ Y tế | Quyết định 2892/QĐ-BYT – Hướng dẫn chẩn đoán và điều trị bệnh béo phì | Quyết định 2892/QĐ-BYT | 2022-10-22 | `verified_secondary_republication_needs_official_pdf` | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-2892-QD-BYT-2022-tai-lieu-Huong-dan-chan-doan-va-dieu-tri-benh-beo-phi-533849.aspx | Mục 4.1, Bảng 4.1 |
| `BYT-02` | Bộ Y tế | Quyết định 5904/QĐ-BYT – Hướng dẫn chẩn đoán, điều trị và quản lý một số bệnh không lây nhiễm tại trạm y tế xã | Quyết định 5904/QĐ-BYT (2019) | 2019-12-20 | `verified_secondary_republication_check_superseding_and_same_number_2021` | https://thuvienphapluat.vn/van-ban/the-thao-y-te/Quyet-dinh-5904-QD-BYT-2019-tai-lieu-Huong-dan-chan-doan-benh-khong-lay-nhiem-tai-tram-y-te-xa-433174.aspx | Bước 3: Phân độ huyết áp |
| `BYT-05` | Bộ Y tế | Quyết định 3192/QĐ-BYT – Hướng dẫn chẩn đoán và điều trị tăng huyết áp | Quyết định 3192/QĐ-BYT | 2010-08-31 | `verified_official_check_superseding_status` | https://kcb.vn/van-ban/huong-dan-chan-doan-va-dieu-tri-tang-huyet-ap.html | Mục 3.1, Bảng 1 |
| `WHO-01` | WHO | Hypertension | — | 2025-09-25 | `verified_official` | https://www.who.int/news-room/fact-sheets/detail/hypertension | Overview; Symptoms; Symptoms |
| `WHO-03` | WHO | Obesity and overweight | — | 2026-10-07 | `verified_official` | https://www.who.int/news-room/fact-sheets/detail/obesity-and-overweight | Definition of overweight and obesity; Health consequences of overweight and obesity |
| `WHO-04` | WHO | Physical activity | — | 2026-11-04 | `verified_official` | https://www.who.int/news-room/fact-sheets/detail/physical-activity/ | Guidelines and recommendations |
| `WHO-02` | WHO | WHO guidelines on physical activity and sedentary behaviour: at a glance | ISBN 978-92-4-001488-6 | 2020-11-25 | `verified_official` | https://www.who.int/publications/i/item/9789240014886 | Khuyến nghị cho người trưởng thành; Physical activity for adults aged 18–64 years |
| `ADA-01` | American Diabetes Association | 2. Diagnosis and Classification of Diabetes: Standards of Care in Diabetes—2026 | DOI 10.2337/dc26-s002 | 2025-12-08 | `verified_official_abstract_and_tables_check_full_pdf` | https://doi.org/10.2337/dc26-s002 | Table 2.1; random plasma glucose; Tables 2.1–2.2; 2-h plasma glucose (75-g OGTT); Tables 2.1–2.2; A1C criteria; Tables 2.1–2.2; fasting plasma glucose |
| `ADA-02` | American Diabetes Association | 6. Glycemic Goals, Hypoglycemia, and Hyperglycemic Crises: Standards of Care in Diabetes—2026 | DOI 10.2337/dc26-s006 | 2025-12-08 | `verified_official_abstract_and_tables_check_full_pdf` | https://doi.org/10.2337/dc26-s006 | Table 6.4; hypoglycemia |
| `AHA-01` | American Heart Association | All About Heart Rate | — | 2024-05-13 | `verified_official` | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse | How do you check if your heart rate is normal?; Medications and heart rate; What is a normal resting heart rate?; When to consult a healthcare professional; When to seek emergency care |
| `AHA-02` | American Heart Association | Low Blood Pressure – When Blood Pressure Is Too Low | — | 2024-05-06 | `verified_official` | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/low-blood-pressure-when-blood-pressure-is-too-low/ | How low is too low for blood pressure? |
| `CDC-01` | CDC | About Sleep | — | 2024-05-15 | `verified_official` | https://www.cdc.gov/sleep/about/ | About sleep quality; Getting enough sleep; Health risks of poor sleep; Tips for better sleep |
| `WHO-05` | WHO | Diabetes | — | N/A | `verified_official_date_not_captured` | https://www.who.int/news-room/fact-sheets/detail/diabetes | Overview; Symptoms; Prevention; Diagnosis and treatment; Prevention; Symptoms |
| `AHA-03` | American Heart Association | Understanding Blood Pressure Readings | — | N/A | `verified_official_date_not_captured` | https://www.heart.org/en/health-topics/high-blood-pressure/understanding-blood-pressure-readings | Blood Pressure Categories; Severe Hypertension |
| `AHA-04` | American Heart Association | Monitoring Your Blood Pressure at Home | — | N/A | `verified_official_date_not_captured` | https://www.heart.org/en/health-topics/high-blood-pressure/understanding-blood-pressure-readings/monitoring-your-blood-pressure-at-home | Choosing a monitor; Preparing to measure; Proper positioning |
| `CDC-02` | CDC | Prevent High Blood Pressure | — | N/A | `verified_official_date_not_captured` | https://www.cdc.gov/high-blood-pressure/prevention/ | Healthy lifestyle habits |
| `CDC-03` | CDC | Adult Activity: An Overview | — | N/A | `verified_official_date_not_captured` | https://www.cdc.gov/physical-activity-basics/guidelines/adults.html | Measuring intensity; Recommended weekly physical activity; Recommended weekly physical activity; Measuring intensity |
| `CDC-05` | CDC | Assessing Your Weight | — | N/A | `verified_official_date_not_captured` | https://www.cdc.gov/healthy-weight-growth/assessing/index.html | Body Mass Index; Waist circumference; Healthy weight loss benefits; Healthy weight loss benefits; Waist circumference |
| `CDC-06` | CDC | Diabetes Testing | — | N/A | `verified_official_date_not_captured` | https://www.cdc.gov/diabetes/diabetes-testing/index.html | A1C test; Fasting blood sugar test; Who should get tested; Who should get tested; A1C test |

## 10. Source-to-Claim Table (All 46 Knowledge Chunks)

| Knowledge ID | Metric | Rule IDs | Medical claim | Organization | Exact document | Section / Page | Direct URL | Verification status |
|---|---|---|---|---|---|---|---|---|
| `BMI-REF` | `bmi` | — | Ngưỡng phân loại BMI châu Á theo Quyết định 2892/QĐ-BYT. | Bộ Y tế | Quyết định 2892/QĐ-BYT – Hướng dẫn chẩn đoán và điều trị bệnh béo phì | Mục 4.1, Bảng 4.1 / N/A (web / no PDF page verified) | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-2892-QD-BYT-2022-tai-lieu-Huong-dan-chan-doan-va-dieu-tri-benh-beo-phi-533849.aspx | `verified_secondary_republication_needs_official_pdf` |
| `BMI-LIMIT` | `bmi` | — | BMI là chỉ số gián tiếp về mỡ cơ thể, không thay thế đánh giá phân bố mỡ. | WHO | Obesity and overweight | Definition of overweight and obesity / N/A (web / no PDF page verified) | https://www.who.int/news-room/fact-sheets/detail/obesity-and-overweight | `verified_official` |
| `BMI-GLOBAL-VS-ASIAN` | `bmi` | BMI-3, BMI-4, BMI-5 | Phân biệt rõ ngưỡng BMI toàn cầu (WHO) và ngưỡng BMI châu Á (Bộ Y tế). | WHO | Obesity and overweight | Definition of overweight and obesity / N/A (web / no PDF page verified) | https://www.who.int/news-room/fact-sheets/detail/obesity-and-overweight | `verified_official` |
| `BMI-RISKS` | `bmi` | BMI-4, BMI-5 | Thừa cân và béo phì liên quan tăng nguy cơ bệnh mạn tính không lây. | WHO | Obesity and overweight | Health consequences of overweight and obesity / N/A (web / no PDF page verified) | https://www.who.int/news-room/fact-sheets/detail/obesity-and-overweight | `verified_official` |
| `BMI-WAIST` | `bmi` | — | Chu vi vòng eo bổ sung cho BMI để đánh giá mỡ bụng. | CDC | Assessing Your Weight | Waist circumference / N/A (web / no PDF page verified) | https://www.cdc.gov/healthy-weight-growth/assessing/index.html | `verified_official_date_not_captured` |
| `WEIGHT-BMI` | `weight` | — | Cân nặng đơn lẻ không đủ để phân loại thừa cân hay thiếu cân. | WHO | Obesity and overweight | Definition of overweight and obesity / N/A (web / no PDF page verified) | https://www.who.int/news-room/fact-sheets/detail/obesity-and-overweight | `verified_official` |
| `WEIGHT-MODEST-LOSS` | `weight` | — | Giảm cân khiêm tốn 5–10% mang lại lợi ích chuyển hóa đáng kể. | CDC | Assessing Your Weight | Healthy weight loss benefits / N/A (web / no PDF page verified) | https://www.cdc.gov/healthy-weight-growth/assessing/index.html | `verified_official_date_not_captured` |
| `BP-GENERAL` | `blood_pressure` | — | Tăng huyết áp cần được xác lập qua đo ở hai ngày khác nhau. | WHO | Hypertension | Overview; Symptoms / N/A (web / no PDF page verified) | https://www.who.int/news-room/fact-sheets/detail/hypertension | `verified_official` |
| `BP-LOW` | `blood_pressure` | BP-02 | Mốc tham chiếu huyết áp thấp 90/60 mmHg cần diễn giải cùng triệu chứng. | American Heart Association | Low Blood Pressure – When Blood Pressure Is Too Low | How low is too low for blood pressure? / N/A (web / no PDF page verified) | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/low-blood-pressure-when-blood-pressure-is-too-low/ | `verified_official` |
| `BP-CLINIC-GRADES` | `blood_pressure` | BP-04, BP-05, BP-06, BP-07, BP-08 | Bảng phân độ huyết áp đo tại cơ sở y tế của Bộ Y tế. | Bộ Y tế | Quyết định 5904/QĐ-BYT – Hướng dẫn chẩn đoán, điều trị và quản lý một số bệnh không lây nhiễm tại trạm y tế xã | Bước 3: Phân độ huyết áp / N/A (web / no PDF page verified) | https://thuvienphapluat.vn/van-ban/the-thao-y-te/Quyet-dinh-5904-QD-BYT-2019-tai-lieu-Huong-dan-chan-doan-benh-khong-lay-nhiem-tai-tram-y-te-xa-433174.aspx | `verified_secondary_republication_check_superseding_and_same_number_2021` |
| `BP-HOME-THRESHOLD` | `blood_pressure` | BP-09, BP-10, BP-12 | Ngưỡng trung bình huyết áp tại nhà ≥135/85 mmHg khác ngưỡng phòng khám. | Bộ Y tế | Quyết định 3192/QĐ-BYT – Hướng dẫn chẩn đoán và điều trị tăng huyết áp | Mục 3.1, Bảng 1 / N/A (web / no PDF page verified) | https://kcb.vn/van-ban/huong-dan-chan-doan-va-dieu-tri-tang-huyet-ap.html | `verified_official_check_superseding_status` |
| `BP-SEVERE-SAFETY` | `blood_pressure` | BP-01 | Mốc cảnh báo huyết áp rất cao và xử trí dấu hiệu nguy hiểm. | Bộ Y tế | Quyết định 1983/QĐ-BYT – Hướng dẫn kiểm soát yếu tố nguy cơ, người có yếu tố nguy cơ, người mắc bệnh không lây nhiễm tại cộng đồng | Phụ lục 1, Bước 6 / N/A (web / no PDF page verified) | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-1983-QD-BYT-2026-Huong-dan-kiem-soat-nguoi-mac-benh-khong-lay-nhiem-tai-cong-dong-713082.aspx | `verified_secondary_republication_needs_official_pdf` |
| `BP-SILENT-SYMPTOMS` | `blood_pressure` | — | Tăng huyết áp thường không có triệu chứng cho đến khi nặng hoặc có biến chứng. | WHO | Hypertension | Symptoms / N/A (web / no PDF page verified) | https://www.who.int/news-room/fact-sheets/detail/hypertension | `verified_official` |
| `BP-AHA-DIFF` | `blood_pressure` | BP-05, BP-06, BP-11 | Khác biệt ngưỡng phân loại tăng huyết áp giữa AHA/ACC và Bộ Y tế/WHO. | American Heart Association | Understanding Blood Pressure Readings | Blood Pressure Categories; Severe Hypertension / N/A (web / no PDF page verified) | https://www.heart.org/en/health-topics/high-blood-pressure/understanding-blood-pressure-readings | `verified_official_date_not_captured` |
| `BP-HOME-PREP` | `blood_pressure` | BP-09, BP-10, BP-12 | Quy trình chuẩn bị và tư thế đo huyết áp tại nhà giúp giảm sai số. | American Heart Association | Monitoring Your Blood Pressure at Home | Choosing a monitor; Preparing to measure; Proper positioning / N/A (web / no PDF page verified) | https://www.heart.org/en/health-topics/high-blood-pressure/understanding-blood-pressure-readings/monitoring-your-blood-pressure-at-home | `verified_official_date_not_captured` |
| `BP-PREVENTION` | `blood_pressure` | — | Các yếu tố lối sống giúp phòng ngừa tăng huyết áp. | CDC | Prevent High Blood Pressure | Healthy lifestyle habits / N/A (web / no PDF page verified) | https://www.cdc.gov/high-blood-pressure/prevention/ | `verified_official_date_not_captured` |
| `GLU-FASTING` | `blood_glucose` | GLU-03, GLU-04, GLU-05 | Ngưỡng glucose huyết tương lúc đói bình thường, tiền đái tháo đường và nghi đái tháo đường. | American Diabetes Association | 2. Diagnosis and Classification of Diabetes: Standards of Care in Diabetes—2026 | Tables 2.1–2.2; fasting plasma glucose / N/A (web / no PDF page verified) | https://doi.org/10.2337/dc26-s002 | `verified_official_abstract_and_tables_check_full_pdf` |
| `GLU-LOW` | `blood_glucose` | GLU-01, GLU-02 | Ngưỡng hạ đường huyết mức 1 (<70 mg/dL) và mức 2 (<54 mg/dL). | American Diabetes Association | 6. Glycemic Goals, Hypoglycemia, and Hyperglycemic Crises: Standards of Care in Diabetes—2026 | Table 6.4; hypoglycemia / N/A (web / no PDF page verified) | https://doi.org/10.2337/dc26-s006 | `verified_official_abstract_and_tables_check_full_pdf` |
| `GLU-LEVEL3-SEVERE` | `blood_glucose` | GLU-01, GLU-02 | Hạ đường huyết mức 3 dựa trên tình trạng cần trợ giúp, không chỉ dựa vào con số. | American Diabetes Association | 6. Glycemic Goals, Hypoglycemia, and Hyperglycemic Crises: Standards of Care in Diabetes—2026 | Table 6.4; hypoglycemia / N/A (web / no PDF page verified) | https://doi.org/10.2337/dc26-s006 | `verified_official_abstract_and_tables_check_full_pdf` |
| `GLU-A1C-CRITERIA` | `blood_glucose` | — | Tiêu chí HbA1c khác ngữ cảnh glucose lúc đói và không quy đổi trực tiếp từ một lần đo. | American Diabetes Association | 2. Diagnosis and Classification of Diabetes: Standards of Care in Diabetes—2026 | Tables 2.1–2.2; A1C criteria / N/A (web / no PDF page verified) | https://doi.org/10.2337/dc26-s002 | `verified_official_abstract_and_tables_check_full_pdf` |
| `GLU-OGTT-2H` | `blood_glucose` | — | Ngưỡng OGTT 2 giờ tách biệt với glucose huyết tương lúc đói. | American Diabetes Association | 2. Diagnosis and Classification of Diabetes: Standards of Care in Diabetes—2026 | Tables 2.1–2.2; 2-h plasma glucose (75-g OGTT) / N/A (web / no PDF page verified) | https://doi.org/10.2337/dc26-s002 | `verified_official_abstract_and_tables_check_full_pdf` |
| `GLU-RANDOM-CRISIS` | `blood_glucose` | — | Ngưỡng glucose bất kỳ ≥200 mg/dL chỉ hợp lệ cùng triệu chứng điển hình hoặc cơn cấp. | American Diabetes Association | 2. Diagnosis and Classification of Diabetes: Standards of Care in Diabetes—2026 | Table 2.1; random plasma glucose / N/A (web / no PDF page verified) | https://doi.org/10.2337/dc26-s002 | `verified_official_abstract_and_tables_check_full_pdf` |
| `GLU-SCREENING-RISK` | `blood_glucose` | — | Đối tượng nên sàng lọc tiền đái tháo đường và đái tháo đường. | CDC | Diabetes Testing | Who should get tested; A1C test / N/A (web / no PDF page verified) | https://www.cdc.gov/diabetes/diabetes-testing/index.html | `verified_official_date_not_captured` |
| `GLU-WHO-SYMPTOMS` | `blood_glucose` | — | Nhận diện triệu chứng đái tháo đường và tính âm thầm của típ 2. | WHO | Diabetes | Symptoms / N/A (web / no PDF page verified) | https://www.who.int/news-room/fact-sheets/detail/diabetes | `verified_official_date_not_captured` |
| `GLU-WHO-PREVENTION` | `blood_glucose` | — | Biện pháp lối sống phòng ngừa đái tháo đường típ 2. | WHO | Diabetes | Prevention / N/A (web / no PDF page verified) | https://www.who.int/news-room/fact-sheets/detail/diabetes | `verified_official_date_not_captured` |
| `HR-REST` | `heart_rate` | — | Khoảng nhịp tim lúc nghỉ tham chiếu 60–100 bpm ở đa số người trưởng thành. | American Heart Association | All About Heart Rate | How do you check if your heart rate is normal? / N/A (web / no PDF page verified) | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse | `verified_official` |
| `HR-ATHLETES` | `heart_rate` | HR-1 | Nhịp tim nghỉ dưới 60 bpm có thể bình thường ở người rèn luyện thể lực tốt. | American Heart Association | All About Heart Rate | What is a normal resting heart rate? / N/A (web / no PDF page verified) | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse | `verified_official` |
| `HR-MEDICATIONS` | `heart_rate` | HR-1, HR-3 | Thuốc chẹn beta làm chậm nhịp tim và ảnh hưởng đánh giá nhịp mục tiêu. | American Heart Association | All About Heart Rate | Medications and heart rate / N/A (web / no PDF page verified) | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse | `verified_official` |
| `HR-MEASUREMENT-CONTEXT` | `heart_rate` | HR-1, HR-2, HR-3 | Nhịp tim tham chiếu 60–100 bpm chỉ áp dụng khi đo trong điều kiện nghỉ ngơi. | American Heart Association | All About Heart Rate | How do you check if your heart rate is normal? / N/A (web / no PDF page verified) | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse | `verified_official` |
| `HR-TACHY-BRADY-LIMITS` | `heart_rate` | HR-1, HR-2, HR-3 | Nhịp ngoài khoảng 60–100 bpm cần đánh giá theo bối cảnh lâm sàng, không tự chẩn đoán. | American Heart Association | All About Heart Rate | When to consult a healthcare professional / N/A (web / no PDF page verified) | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse | `verified_official` |
| `HR-EMERGENCY-SIGNS` | `heart_rate` | HR-1, HR-3 | Triệu chứng cảnh báo cấp cứu khi kèm nhịp tim bất thường. | American Heart Association | All About Heart Rate | When to seek emergency care / N/A (web / no PDF page verified) | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse | `verified_official` |
| `SLEEP-AGE` | `sleep` | — | Khuyến nghị số giờ ngủ theo nhóm tuổi người trưởng thành. | CDC | About Sleep | Getting enough sleep / N/A (web / no PDF page verified) | https://www.cdc.gov/sleep/about/ | `verified_official` |
| `SLEEP-CARDIOMETABOLIC` | `sleep` | SLP-A1, SLP-B1, SLP-C1 | Thiếu ngủ kéo dài tăng nguy cơ bệnh tim mạch và đái tháo đường típ 2. | CDC | About Sleep | Health risks of poor sleep / N/A (web / no PDF page verified) | https://www.cdc.gov/sleep/about/ | `verified_official` |
| `SLEEP-WEIGHT-MENTAL` | `sleep` | SLP-A1, SLP-B1, SLP-C1 | Thiếu ngủ ảnh hưởng cân nặng, sức khỏe tâm thần, miễn dịch và an toàn. | CDC | About Sleep | Health risks of poor sleep / N/A (web / no PDF page verified) | https://www.cdc.gov/sleep/about/ | `verified_official` |
| `SLEEP-DURATION-QUALITY` | `sleep` | SLP-A2, SLP-B2, SLP-C2 | Thời lượng ngủ không thay thế được đánh giá chất lượng giấc ngủ. | CDC | About Sleep | About sleep quality / N/A (web / no PDF page verified) | https://www.cdc.gov/sleep/about/ | `verified_official` |
| `SLEEP-HYGIENE-SCHEDULE` | `sleep` | — | Lịch ngủ đều đặn và môi trường phòng ngủ hỗ trợ cải thiện giấc ngủ. | CDC | About Sleep | Tips for better sleep / N/A (web / no PDF page verified) | https://www.cdc.gov/sleep/about/ | `verified_official` |
| `SLEEP-HYGIENE-HABITS` | `sleep` | — | Hạn chế màn hình, caffeine, rượu bia và nicotine trước giờ ngủ. | CDC | About Sleep | Tips for better sleep / N/A (web / no PDF page verified) | https://www.cdc.gov/sleep/about/ | `verified_official` |
| `SLEEP-EXERCISE-TIMING` | `sleep` | — | Vận động ban ngày hỗ trợ giấc ngủ nhưng nên tránh tập nặng quá sát giờ ngủ. | CDC | About Sleep | Tips for better sleep / N/A (web / no PDF page verified) | https://www.cdc.gov/sleep/about/ | `verified_official` |
| `STEPS-ACTIVITY` | `steps` | — | Khuyến nghị aerobic hàng tuần tính theo thời lượng và cường độ, không theo số bước. | WHO | WHO guidelines on physical activity and sedentary behaviour: at a glance | Khuyến nghị cho người trưởng thành / N/A (web / no PDF page verified) | https://www.who.int/publications/i/item/9789240014886 | `verified_official` |
| `STEPS-VIGOROUS-EQUIV` | `steps` | — | Khuyến nghị aerobic cường độ mạnh 75–150 phút/tuần hoặc phối hợp tương đương. | WHO | WHO guidelines on physical activity and sedentary behaviour: at a glance | Physical activity for adults aged 18–64 years / N/A (web / no PDF page verified) | https://www.who.int/publications/i/item/9789240014886 | `verified_official` |
| `STEPS-STRENGTH` | `steps` | — | Tập kháng lực cho các nhóm cơ lớn tối thiểu 2 ngày/tuần. | WHO | WHO guidelines on physical activity and sedentary behaviour: at a glance | Physical activity for adults aged 18–64 years / N/A (web / no PDF page verified) | https://www.who.int/publications/i/item/9789240014886 | `verified_official` |
| `STEPS-SEDENTARY` | `steps` | — | Giảm thời gian ngồi tĩnh tại và thay thế bằng vận động ở mọi cường độ. | WHO | Physical activity | Guidelines and recommendations / N/A (web / no PDF page verified) | https://www.who.int/news-room/fact-sheets/detail/physical-activity/ | `verified_official` |
| `STEPS-BYT-COMMUNITY` | `steps` | — | Khuyến nghị vận động trong nước nhất quán với hướng dẫn WHO. | Bộ Y tế | Quyết định 1983/QĐ-BYT – Hướng dẫn kiểm soát yếu tố nguy cơ, người có yếu tố nguy cơ, người mắc bệnh không lây nhiễm tại cộng đồng | Phụ lục 2, bảng vận động / N/A (web / no PDF page verified) | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-1983-QD-BYT-2026-Huong-dan-kiem-soat-nguoi-mac-benh-khong-lay-nhiem-tai-cong-dong-713082.aspx | `verified_secondary_republication_needs_official_pdf` |
| `STEPS-TALK-TEST` | `steps` | — | Cách tự ước lượng cường độ vận động vừa và mạnh bằng quy tắc nói chuyện. | CDC | Adult Activity: An Overview | Measuring intensity / N/A (web / no PDF page verified) | https://www.cdc.gov/physical-activity-basics/guidelines/adults.html | `verified_official_date_not_captured` |
| `STEPS-NO-10K-RULE` | `steps` | — | Không dùng mốc 10.000 bước/ngày như ngưỡng chẩn đoán y khoa. | WHO | WHO guidelines on physical activity and sedentary behaviour: at a glance | Khuyến nghị cho người trưởng thành / N/A (web / no PDF page verified) | https://www.who.int/publications/i/item/9789240014886 | `verified_official` |
| `STEPS-WEEKLY-SPREAD` | `steps` | — | Có thể chia nhỏ 150 phút vận động vừa/tuần theo lịch linh hoạt. | CDC | Adult Activity: An Overview | Recommended weekly physical activity / N/A (web / no PDF page verified) | https://www.cdc.gov/physical-activity-basics/guidelines/adults.html | `verified_official_date_not_captured` |

### Rule-Level Attribution Table (All 32 Clinical Rules)

| Rule ID | Metric | Label | Level | Source IDs | Organizations | Primary URL |
|---|---|---|---|---|---|---|
| `BMI-1` | `bmi` | Thiếu cân | `caution` | BYT-01 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-2892-QD-BYT-2022-tai-lieu-Huong-dan-chan-doan-va-dieu-tri-benh-beo-phi-533849.aspx |
| `BMI-2` | `bmi` | Trong khoảng BMI tham chiếu | `normal` | BYT-01, BYT-06 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-2892-QD-BYT-2022-tai-lieu-Huong-dan-chan-doan-va-dieu-tri-benh-beo-phi-533849.aspx |
| `BMI-3` | `bmi` | Thừa cân | `caution` | BYT-01, BYT-06 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-2892-QD-BYT-2022-tai-lieu-Huong-dan-chan-doan-va-dieu-tri-benh-beo-phi-533849.aspx |
| `BMI-4` | `bmi` | Béo phì độ I (theo BMI) | `alert` | BYT-01, BYT-06 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-2892-QD-BYT-2022-tai-lieu-Huong-dan-chan-doan-va-dieu-tri-benh-beo-phi-533849.aspx |
| `BMI-5` | `bmi` | Béo phì độ II (theo BMI) | `alert` | BYT-01, BYT-06 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-2892-QD-BYT-2022-tai-lieu-Huong-dan-chan-doan-va-dieu-tri-benh-beo-phi-533849.aspx |
| `BP-01` | `blood_pressure` | Huyết áp rất cao, cần đánh giá y tế ngay | `alert` | BYT-06, BYT-02, WHO-01 | Bộ Y tế, WHO | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-1983-QD-BYT-2026-Huong-dan-kiem-soat-nguoi-mac-benh-khong-lay-nhiem-tai-cong-dong-713082.aspx |
| `BP-04` | `blood_pressure` | Trong khoảng tăng huyết áp độ 2 | `alert` | BYT-02, BYT-06 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/the-thao-y-te/Quyet-dinh-5904-QD-BYT-2019-tai-lieu-Huong-dan-chan-doan-benh-khong-lay-nhiem-tai-tram-y-te-xa-433174.aspx |
| `BP-05` | `blood_pressure` | Trong khoảng tăng huyết áp độ 1 | `alert` | BYT-02, BYT-06 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/the-thao-y-te/Quyet-dinh-5904-QD-BYT-2019-tai-lieu-Huong-dan-chan-doan-benh-khong-lay-nhiem-tai-tram-y-te-xa-433174.aspx |
| `BP-09` | `blood_pressure` | Trung bình huyết áp tại nhà vượt ngưỡng | `alert` | BYT-05 | Bộ Y tế | https://kcb.vn/van-ban/huong-dan-chan-doan-va-dieu-tri-tang-huyet-ap.html |
| `BP-11` | `blood_pressure` | Số đo huyết áp cao, cần xác minh | `alert` | WHO-01, BYT-06 | Bộ Y tế, WHO | https://www.who.int/news-room/fact-sheets/detail/hypertension |
| `BP-12` | `blood_pressure` | Số đo tại nhà cần theo dõi thêm | `caution` | BYT-05 | Bộ Y tế | https://kcb.vn/van-ban/huong-dan-chan-doan-va-dieu-tri-tang-huyet-ap.html |
| `BP-02` | `blood_pressure` | Có thành phần huyết áp thấp | `caution` | AHA-02 | American Heart Association | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/low-blood-pressure-when-blood-pressure-is-too-low/ |
| `BP-06` | `blood_pressure` | Tiền tăng huyết áp (khoảng tham chiếu tại cơ sở y tế) | `caution` | BYT-02, BYT-06 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/the-thao-y-te/Quyet-dinh-5904-QD-BYT-2019-tai-lieu-Huong-dan-chan-doan-benh-khong-lay-nhiem-tai-tram-y-te-xa-433174.aspx |
| `BP-07` | `blood_pressure` | Huyết áp bình thường | `normal` | BYT-02 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/the-thao-y-te/Quyet-dinh-5904-QD-BYT-2019-tai-lieu-Huong-dan-chan-doan-benh-khong-lay-nhiem-tai-tram-y-te-xa-433174.aspx |
| `BP-08` | `blood_pressure` | Huyết áp tối ưu | `normal` | BYT-02 | Bộ Y tế | https://thuvienphapluat.vn/van-ban/the-thao-y-te/Quyet-dinh-5904-QD-BYT-2019-tai-lieu-Huong-dan-chan-doan-benh-khong-lay-nhiem-tai-tram-y-te-xa-433174.aspx |
| `BP-10` | `blood_pressure` | Trung bình tại nhà dưới ngưỡng tăng huyết áp | `normal` | BYT-05 | Bộ Y tế | https://kcb.vn/van-ban/huong-dan-chan-doan-va-dieu-tri-tang-huyet-ap.html |
| `GLU-01` | `blood_glucose` | Đường huyết rất thấp | `alert` | ADA-02 | American Diabetes Association | https://doi.org/10.2337/dc26-s006 |
| `GLU-02` | `blood_glucose` | Đường huyết thấp | `alert` | ADA-02 | American Diabetes Association | https://doi.org/10.2337/dc26-s006 |
| `GLU-03` | `blood_glucose` | Trong khoảng tham chiếu lúc đói | `normal` | BYT-06, ADA-01, ADA-02 | American Diabetes Association, Bộ Y tế | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-1983-QD-BYT-2026-Huong-dan-kiem-soat-nguoi-mac-benh-khong-lay-nhiem-tai-cong-dong-713082.aspx |
| `GLU-04` | `blood_glucose` | Đường huyết lúc đói cao hơn tham chiếu | `caution` | BYT-06, ADA-01 | American Diabetes Association, Bộ Y tế | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-1983-QD-BYT-2026-Huong-dan-kiem-soat-nguoi-mac-benh-khong-lay-nhiem-tai-cong-dong-713082.aspx |
| `GLU-05` | `blood_glucose` | Đường huyết lúc đói cao | `alert` | BYT-06, ADA-01 | American Diabetes Association, Bộ Y tế | https://thuvienphapluat.vn/van-ban/The-thao-Y-te/Quyet-dinh-1983-QD-BYT-2026-Huong-dan-kiem-soat-nguoi-mac-benh-khong-lay-nhiem-tai-cong-dong-713082.aspx |
| `HR-1` | `heart_rate` | Nhịp tim lúc nghỉ thấp | `caution` | AHA-01 | American Heart Association | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse |
| `HR-2` | `heart_rate` | Nhịp tim lúc nghỉ trong khoảng tham chiếu | `normal` | AHA-01 | American Heart Association | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse |
| `HR-3` | `heart_rate` | Nhịp tim lúc nghỉ cao | `caution` | AHA-01 | American Heart Association | https://www.heart.org/en/health-topics/high-blood-pressure/the-facts-about-high-blood-pressure/all-about-heart-rate-pulse |
| `SLP-A1` | `sleep` | Ngủ dưới thời lượng khuyến nghị | `caution` | CDC-01 | CDC | https://www.cdc.gov/sleep/about/ |
| `SLP-A2` | `sleep` | Đạt thời lượng ngủ khuyến nghị | `normal` | CDC-01 | CDC | https://www.cdc.gov/sleep/about/ |
| `SLP-B1` | `sleep` | Ngủ dưới thời lượng khuyến nghị | `caution` | CDC-01 | CDC | https://www.cdc.gov/sleep/about/ |
| `SLP-B2` | `sleep` | Đạt thời lượng ngủ khuyến nghị | `normal` | CDC-01 | CDC | https://www.cdc.gov/sleep/about/ |
| `SLP-B3` | `sleep` | Ngủ trên khoảng thời lượng khuyến nghị | `caution` | CDC-01 | CDC | https://www.cdc.gov/sleep/about/ |
| `SLP-C1` | `sleep` | Ngủ dưới thời lượng khuyến nghị | `caution` | CDC-01 | CDC | https://www.cdc.gov/sleep/about/ |
| `SLP-C2` | `sleep` | Đạt thời lượng ngủ khuyến nghị | `normal` | CDC-01 | CDC | https://www.cdc.gov/sleep/about/ |
| `SLP-C3` | `sleep` | Ngủ trên khoảng thời lượng khuyến nghị | `caution` | CDC-01 | CDC | https://www.cdc.gov/sleep/about/ |

## 11. Conflicting, Population-Specific, or Superseded References

1. **BMI cutoffs (`BYT-01`/`BYT-06` vs `WHO-03`):** WHO global cutoffs are overweight ≥25, obesity ≥30. Vietnam Ministry of Health Asian-adult cutoffs are overweight ≥23, obesity class I ≥25, class II ≥30. HealthFlow keeps Asian-adult rules in `health_rules.json` and never mixes both scales.
2. **Blood pressure categories (`BYT-02`/`WHO-01` vs `AHA-03`):** AHA/ACC classifies Stage 1 hypertension at 130–139/80–89 mmHg and Stage 2 at ≥140/≥90 mmHg; WHO/BYT use ≥140/90 mmHg in clinic. HealthFlow preserves BYT/WHO clinic grades and separately labels home-average ≥135/85 (`BYT-05`).
3. **Very high BP safety flag (`BYT-06` vs `WHO-01`/`AHA-03`):** `BP-01` triggers conservatively at systolic ≥180 OR diastolic ≥110 mmHg per BYT guidance, whereas WHO/AHA cite 180/120 mmHg.
4. **Waist circumference (`CDC-05`):** US thresholds (>35 in women, >40 in men) are explicitly labeled as US population reference — not Vietnam-specific thresholds.
5. **Decision number collision (`BYT-02` — `5904/QĐ-BYT`):** `5904/QĐ-BYT` dated `2019-12-20` covers NCD management at commune health stations; a separate `5904/QĐ-BYT` dated `2021-12-29` covers COVID-19 rehabilitation. Always cite full date + title.
6. **Older guideline validity (`BYT-05` — `3192/QĐ-BYT` dated `2010-08-31`):** Still hosted on `kcb.vn`, requires official legal-status check for any superseding Bộ Y tế hypertension guideline.

## 12. Entries Requiring Qualified Medical Review

- All 32 deterministic rules in `assets/health/health_rules.json` (`scope.clinical_review_required = true`).
- Emergency/safety escalation flags: `BP-01`, `GLU-01`, `GLU-02` (never delayed by LLM).
- `BP-02` low-BP single-component screening heuristic (`systolic < 90 OR diastolic < 60`).
- Application of `ADA-02` diabetes hypoglycemia thresholds (`<70`, `<54 mg/dL`) to non-diabetic users.
- Pregnancy, pediatric (<18), chronic kidney/heart disease, and medication-specific exceptions (out of rule-set scope).

## 13. Unverified / Secondary References & Gaps

- `BYT-01` (`2892/QĐ-BYT`), `BYT-02` (`5904/QĐ-BYT`, 2019), `BYT-06` (`1983/QĐ-BYT`, 2026) currently point to `thuvienphapluat.vn` secondary republications. Direct official PDFs from `moh.gov.vn` / `kcb.vn` / government portals could not be verified programmatically here; **printed page numbers are intentionally recorded as `null`**.
- `ADA-01` and `ADA-02` (`doi.org/10.2337/dc26-s002`, `dc26-s006`) tables were verified via search snippets referencing the Diabetes Care 2026 supplement; full PDF printed page numbers are recorded as `null`.
- Seven newly added web pages (`WHO-05`, `AHA-03`, `AHA-04`, `CDC-02`, `CDC-03`, `CDC-05`, `CDC-06`) did not expose unambiguous publication dates in the fetched summaries; `publication_date` is recorded as `null` rather than estimated.

## 14. Automated Validation Results

- Python JSON & citation integrity check: executed on `2026-12-19` (46 unique chunks, 20 sources, 32 rules, 0 broken references, 0 placeholder URLs).
- Flutter automated tests (`test/health_knowledge_validation_test.dart`, `test/health_rag_service_test.dart`, `test/health_rule_engine_test.dart`, `test/health_assessor_test.dart`): **NOT executed in this environment** (`flutter`/`dart` not installed on Windows host and `localhost/ssiic_flutter` image is not present in `podman-dev`). Run in Flutter container once available.
