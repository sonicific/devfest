# Cymbal Pets — KPI & Metrics Specification (`metrics_spec.md`)

> **Project**: `gen-lang-client-0634138993` | **Dataset**: `cymbal_pets` (BigQuery) + `cymbal-pets-cloudsql` (Cloud SQL PostgreSQL) + `gs://gen-lang-client-0634138993-cymbal-pets-raw/promo_events.json` (GCS)  
> **Scope**: `2023-01-02` to `2025-02-16` (1,970,000 orders; 4,366,985 order line items; 92,100 registered customers)

---

## 1. Kiến trúc nguồn dữ liệu & Nguyên tắc đối soát (Cross-Source Reconciliation)

| Nguồn dữ liệu | Vị trí / Kết nối | Bảng / Tệp | Vai trò trong hệ thống KPI |
| :--- | :--- | :--- | :--- |
| **BigQuery** | `gen-lang-client-0634138993.cymbal_pets` | `orders`, `order_items` | Nguồn giao dịch chính (Order header & line-item net revenue). `order_items.price` là tổng tiền sau chiết khấu của dòng hàng (`unit_price * quantity` sau discount). |
| **Cloud SQL (PostgreSQL 15)** | `gen-lang-client-0634138993.us.cymbal-pets-cloudsql` (`cymbal_pets_ops`) | `customers`, `products`, `pet_profiles` | Master data: phân loại khách hàng (`customer_type`: `Individual` vs `Business`, `signup_date`, `loyalty_member`) và giá niêm yết / giá vốn (`products.price`, `products.cost`). |
| **Cloud Storage (GCS)** | `gs://gen-lang-client-0634138993-cymbal-pets-raw/` | `promo_events.json` | Metadata chiến dịch khuyến mãi (`PROMO-SUMMER` / `PETSUMMER15`, `PROMO-LOYALTY` / `LOYAL10`, `PROMO-B2BWHOLESALE` / `BIGORDER25`). |

### Quy tắc làm sạch & chuẩn hóa khi đối soát
1. **Guest Checkout (`customer_id IS NULL`)**: Có 640,900 đơn hàng B2C (`Online` / `Offline`) không gắn `customer_id`. Không loại bỏ khỏi doanh thu toàn công ty; phân loại là `B2C` (`Guest/Individual`).
2. **Định nghĩa phân khúc B2B vs B2C**:
   - **B2B**: `o.order_type = 'B2B-Wholesale'` (khớp 100% với `customers.customer_type = 'Business'`, 100 khách hàng đăng ký từ `2025-01-01` đến `2025-01-28`, 25,000 đơn hàng trong `2025-01`).
   - **B2C**: `o.order_type IN ('Online', 'Offline')` (khớp với `customers.customer_type = 'Individual'` hoặc Guest `customer_id IS NULL`).
3. **Đối soát Promo (`orders.promo_code` vs `promo_events.json`)**:
   - Trong `promo_events.json` có 3 chiến dịch: `PETSUMMER15` (06/2024), `LOYAL10` (12/2024), `BIGORDER25` (01/2025).
   - Thực tế trong `cymbal_pets.orders`, chỉ có `BIGORDER25` phát sinh mã trên đơn (`22,913` đơn trong `2025-01`, tất cả đều thuộc `B2B-Wholesale`).
   - **Bất thường đối soát**: `2,087` đơn `B2B-Wholesale` còn lại có `promo_code IS NULL` nhưng vẫn có `net_revenue / gross_list_revenue = 0.75` (tức đã bị áp mức chiết khấu 25% vào `order_items.price` dù thiếu mã `promo_code`).

---

## 2. Bộ KPI cốt lõi (Core KPIs)

### 2.1. Net Revenue (Doanh thu thuần)
- **Định nghĩa**: Tổng doanh thu thực thu từ các dòng sản phẩm sau khi đã trừ mọi khoản chiết khấu khuyến mãi.
- **Tử số**: $\sum \text{order\_items.price}$ (lưu ý: trong schema `cymbal_pets.order_items`, cột `price` đã là line-item total = `unit_price * quantity` sau discount).
- **Mẫu số**: Không áp dụng (chỉ số cộng dồn tuyệt đối, đơn vị: USD `$`).
- **Công thức SQL**:
  ```sql
  ROUND(SUM(oi.price), 2) AS net_revenue
  ```

### 2.2. AOV — Average Order Value (Giá trị đơn hàng trung bình)
- **Định nghĩa**: Giá trị doanh thu thuần bình quân trên mỗi đơn hàng hợp lệ.
- **Tử số**: $\text{Net Revenue} = \sum_{i \in \text{orders}} \text{order\_net\_revenue}_i$
- **Mẫu số**: $\text{Total Orders} = \text{COUNT(DISTINCT order\_id)}$
- **Công thức SQL**:
  ```sql
  ROUND(SAFE_DIVIDE(SUM(order_net_revenue), COUNT(DISTINCT order_id)), 2) AS aov
  ```

### 2.3. Tỷ trọng B2B / B2C (B2B & B2C Revenue Share / Order Share)
- **Định nghĩa**: Tỷ lệ đóng góp của phân khúc B2B (`order_type = 'B2B-Wholesale'`) và B2C (`order_type IN ('Online', 'Offline')`) trên tổng Net Revenue và tổng Orders.
- **Tử số (B2B Revenue Share)**: $\sum_{\text{order\_type} = \text{'B2B-Wholesale'}} \text{order\_net\_revenue}$
- **Tử số (B2C Revenue Share)**: $\sum_{\text{order\_type} \in \{\text{'Online'}, \text{'Offline'}\}} \text{order\_net\_revenue}$
- **Mẫu số**: $\text{Total Net Revenue}$ (hoặc $\text{Total Orders}$ đối với tỷ trọng đơn hàng).
- **Công thức SQL**:
  ```sql
  ROUND(SAFE_DIVIDE(SUM(IF(order_type = 'B2B-Wholesale', order_net_revenue, 0)), SUM(order_net_revenue)) * 100, 2) AS b2b_revenue_share_pct,
  ROUND(SAFE_DIVIDE(SUM(IF(order_type IN ('Online', 'Offline'), order_net_revenue, 0)), SUM(order_net_revenue)) * 100, 2) AS b2c_revenue_share_pct
  ```

### 2.4. Promo Rate (Tỷ lệ đơn hàng sử dụng mã khuyến mãi)
- **Định nghĩa**: Phần trăm số đơn hàng có gắn mã khuyến mãi (`promo_code IS NOT NULL` và không rỗng) trên tổng số đơn hàng.
- **Tử số**: $\text{COUNTIF(promo\_code IS NOT NULL AND TRIM(promo\_code) != '')}$
- **Mẫu số**: $\text{COUNT(DISTINCT order\_id)}$
- **Công thức SQL**:
  ```sql
  ROUND(SAFE_DIVIDE(COUNTIF(promo_code IS NOT NULL AND TRIM(promo_code) != ''), COUNT(DISTINCT order_id)) * 100, 2) AS promo_rate_pct
  ```

### 2.5. Chỉ số bổ trợ chẩn đoán (Diagnostic Supporting Metrics)
- **Gross List Revenue**: $\sum (\text{products.price} \times \text{order\_items.quantity})$ — Doanh thu theo giá niêm yết từ Cloud SQL `products`.
- **Gross Margin (\$)**: $\text{Net Revenue} - \sum (\text{products.cost} \times \text{order\_items.quantity})$.
- **Gross Margin (%)**: $\text{SAFE\_DIVIDE}(\text{Gross Margin}, \text{Net Revenue}) \times 100$.
- **Average Units per Order**: $\text{SAFE\_DIVIDE}(\sum \text{quantity}, \text{COUNT(DISTINCT order\_id)})$.

---

## 3. Quy chuẩn tối ưu SQL trên BigQuery
1. **Cấm `SELECT *`**: Mọi truy vấn (bao gồm cả câu lệnh bên trong `EXTERNAL_QUERY`) chỉ chọn đúng các cột cần thiết (Column Pruning).
2. **Lọc Partition / Date sớm (Predicate Pushdown)**: Đưa điều kiện `WHERE order_date BETWEEN ...` ngay tại CTE đọc bảng nguồn `orders` và bảng mart đã partition `fct_customer_orders` trước khi `JOIN`.
3. **Pre-aggregation trước Join**: Tổng hợp `order_items` theo `order_id` trước khi join với `orders` và `customers` để tránh nhân bản dòng và giảm shuffle.
4. **Kiểm chứng chi phí**: Toàn bộ truy vấn trong `sql/01_metrics_check.sql` và `sql/04_forecast.sql` được kiểm tra bằng `bq query --dry_run` và lưu kết quả tại `logs/bq_dryrun.txt`.
