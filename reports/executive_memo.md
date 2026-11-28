# Executive Memo: Chẩn đoán Suy giảm AOV & Biên Lợi nhuận — Kế hoạch Hành động 30 Ngày

**Kính gửi:** Ban Giám đốc & Lãnh đạo Phòng Kinh doanh — Cymbal Pets  
**Từ:** Đội ngũ Data & Analytics (`cymbal-challenge-team`)  
**Ngày:** 2026-11-28 (Dữ liệu cập nhật đến `2025-02-16`)  
**Nguồn dữ liệu chuẩn hóa:** `gen-lang-client-0634138993.cymbal_pets_analytics.fct_customer_orders` (đối soát từ BigQuery, Cloud SQL `cymbal-pets-cloudsql`, và GCS `promo_events.json`)

---

## 1. Tóm tắt Chẩn đoán (Executive Summary)

Trong tháng **01/2025**, doanh thu thuần toàn công ty đạt **\$12,412,184.72** (+2.86% so với tháng 12/2024), nhưng **AOV toàn công ty bất ngờ giảm mạnh -6.63%** (từ **\$109.59** tháng 12/2024 xuống còn **\$102.32** tháng 01/2025) và **Biên lợi nhuận gộp (Gross Margin %) giảm -3.16 điểm %** (từ **36.82%** xuống **33.66%**).

**Nguyên nhân gốc rễ (Root Cause):**
1. **Phân khúc B2C hoàn toàn khỏe mạnh**: Trong tháng 01/2025, 96,313 đơn B2C (`Online` & `Offline`) duy trì AOV ổn định ở mức **\$109.88** (Online Individual \$108.92, Online Guest \$112.11, Offline Individual \$108.13, Offline Guest \$111.90) và Gross Margin **37.21%**.
2. **Đứt gãy đến từ nhóm B2B mới (`B2B-Wholesale`) & mã `BIGORDER25`**:
   - Từ `2025-01-01` đến `2025-01-28`, có **100 khách hàng `Business` mới** đăng ký và đặt **25,000 đơn `B2B-Wholesale`** (chiếm **15.25%** tổng doanh thu tháng 01/2025 = **\$1,892,967.36**).
   - Trong đó **22,913 đơn (91.65%)** sử dụng mã **`BIGORDER25`** (giảm **25%**, theo `promo_events.json`), đẩy Promo Rate toàn công ty từ **0.00%** lên **18.89%**. *(Lưu ý đối soát: 2,087 đơn B2B còn lại tuy `promo_code IS NULL` nhưng vẫn bị áp giảm giá 25% vào `order_items.price`, tức lỗ hổng cấu hình giá kênh B2B-Wholesale).*
   - Do điều kiện `min_order_quantity` của `BIGORDER25` chỉ là **2 sản phẩm**, khách B2B đặt trung bình **5.00 sản phẩm/đơn** (thấp hơn cả B2C là **5.55 sản phẩm/đơn**), khiến AOV B2B chỉ đạt **\$75.72** và **Gross Margin % sụp đổ từ 37.21% xuống còn 16.01%**.
   - Khi `BIGORDER25` hết hạn vào `2025-01-31`, toàn bộ 100 khách B2B **ngừng đặt hàng hoàn toàn (0 đơn)** trong tháng 02/2025 (`2025-02-01` – `2025-02-16`), khiến AOV toàn công ty tự động hồi phục về **\$110.29**.

---

## 2. Dự báo 30 Ngày (`AI.FORECAST`, 2025-02-17 → 2025-03-18, Độ tin cậy 95%)

Kết quả chạy `AI.FORECAST` (`horizon = 30`, `confidence_level = 0.95`) từ `sql/04_forecast.sql` trên bảng dbt mart `fct_customer_orders`:

| Kịch bản (`scenario`) | Tổng Doanh thu 30 ngày (\$) | TB Ngày (\$) | Cận dưới 95% (30 ngày) | Cận trên 95% (30 ngày) | Biên độ dao động (95% CI) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **1. `baseline_all_channels`** *(Bao gồm nhiễu B2B tháng 01)* | **\$6,651,288.87** | \$221,709.63 | \$5,765,577.28 | \$8,157,878.86 | \$2,392,301.58 |
| **2. `b2c_core_ex_b2b_promo`** *(Chỉ B2C hữu cơ)* | **\$6,526,768.11** | \$217,558.94 | \$5,781,778.57 | \$7,446,247.51 | \$1,664,468.94 |
| **Chênh lệch (Baseline vs B2C Core)** | **+\$124,520.76 (+1.91%)** | +\$4,150.69 | -\$16,201.29 | +\$711,631.35 | +\$727,832.64 |

### Nhận định từ mô hình dự báo
- **Rủi ro hoạch định tồn kho & ngân sách**: Dù mức dự báo trung tâm chỉ chênh **+1.91%**, nhiễu từ đợt chạy `BIGORDER25` làm **cận trên 95% phình thêm +\$711,631.35**, dễ khiến Supply Chain nhập dư hàng nếu dùng kịch bản Baseline.
- **Tác động lợi nhuận**: Với biên lợi nhuận B2C **37.21%**, kịch bản `b2c_core_ex_b2b_promo` mang lại khoảng **\$2,428,610** lãi gộp trong 30 ngày. Nếu lặp lại `BIGORDER25` không kiểm soát (biên 16.01%), mỗi \$1.89M doanh thu B2B chỉ tạo ra **\$303,003** lãi gộp nhưng làm pha loãng biên toàn công ty mất **-3.16 điểm %**.

---

## 3. Kế hoạch Hành động Định lượng (Quantified Next Steps)

| # | Hành động cụ thể | Ngưỡng kích hoạt / Kiểm soát (Action Threshold) | Tác động định lượng dự kiến (\$, %) | Bộ phận phụ trách |
| :- | :--- | :--- | :--- | :--- |
| **1** | **Tái cấu trúc điều kiện mã `BIGORDER25` thành chiết khấu bậc thang (Tiered Volume Discount)** | Nâng `min_order_quantity` từ `2` lên **≥ 15 sản phẩm/đơn** (hoặc giá trị đơn gốc **≥ \$300**); giới hạn chiết khấu tối đa **12–15%** thay vì 25% phẳng. | • Nâng AOV B2B từ **\$75.72 → ≥ \$255.00** (+237%).<br>• Phục hồi Gross Margin B2B từ **16.01% → ≥ 25.6%–28.3%**.<br>• Bảo toàn **+\$180,000 – \$230,000** lãi gộp/tháng nếu giữ được 100% sản lượng B2B. | **Marketing Ops & Pricing Team** |
| **2** | **Vá lỗi áp giá mặc định kênh `B2B-Wholesale` khi không có `promo_code`** | Kiểm toán & khóa rule giảm giá tự động 25% trên `order_items.price` cho `B2B-Wholesale`; bắt buộc `promo_code` hợp lệ mới được chiết khấu (`0%` nếu `promo_code IS NULL`). | • Ngăn chặn thất thoát doanh thu trên **2,087 đơn/tháng** (trị giá **\$52,401/tháng** chiết khấu ngoài kiểm soát).<br>• Đưa tỷ lệ sai lệch đối soát (`promo_code IS NULL` nhưng vẫn giảm giá) từ **8.35% → 0.00%**. | **Engineering / Order Management & Finance** |
| **3** | **Chiến dịch Win-back 100 khách hàng `Business` đã churn trong tháng 02/2025** | Nhắm đúng cohort **100 `Business` accounts** đăng ký `01/2025` có `0` đơn trong `02/2025`; áp gói hợp đồng B2B định kỳ (auto-replenish) giảm **10%** cho đơn **≥ \$300**. | • Mục tiêu kích hoạt lại **30%–40%** cohort (30–40 khách B2B).<br>• Bổ sung **+\$450,000 – \$650,000** Net Revenue/tháng ở biên gộp **≥ 30%** (thay vì 16%). | **B2B Sales & Account Management** |
| **4** | **Chuẩn hóa hoạch định cung ứng theo `b2c_core_ex_b2b_promo` + Cảnh báo CI/CD** | Dùng kịch bản **`b2c_core_ex_b2b_promo` (\$6.53M / 30 ngày)** làm đường cơ sở nhập hàng; thiết lập alert trong dbt/BI nếu `AOV < \$105.00` hoặc `Gross Margin % < 34.0%` trong 3 ngày liên tiếp. | • Tránh rủi ro nhập dư tồn kho theo cận trên nhiễu (**\$711.6K**).<br>• Phát hiện sớm biến động biên lợi nhuận trong **≤ 24h** thay vì cuối tháng. | **Supply Chain & Data Engineering** |
