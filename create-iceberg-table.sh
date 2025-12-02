#!/bin/bash

# ============================================
# Создание тестовой Iceberg таблицы
# Запускать после инициализации Kylin
# ============================================

echo "=========================================="
echo "Создание Iceberg таблицы в Kylin"
echo "=========================================="

# Проверяем, что Kylin запущен
if ! docker exec kylin5 curl -s -u ADMIN:KYLIN "http://localhost:7070/kylin/api/projects" > /dev/null 2>&1; then
    echo "❌ Kylin не запущен или не доступен"
    exit 1
fi

echo "[1/2] Создаём Iceberg таблицу через Spark SQL..."

docker exec -i kylin5 /home/kylin/apache-kylin-5.0.2-bin/spark/bin/spark-sql \
  --conf spark.sql.catalog.spark_catalog=org.apache.iceberg.spark.SparkSessionCatalog \
  --conf spark.sql.catalog.spark_catalog.type=hive \
  --conf spark.sql.extensions=org.apache.iceberg.spark.extensions.IcebergSparkSessionExtensions \
  --conf spark.hadoop.fs.s3a.endpoint=http://minio:9000 \
  --conf spark.hadoop.fs.s3a.access.key=admin \
  --conf spark.hadoop.fs.s3a.secret.key=password123 \
  --conf spark.hadoop.fs.s3a.path.style.access=true \
  --conf spark.hadoop.fs.s3a.impl=org.apache.hadoop.fs.s3a.S3AFileSystem \
  -e "
-- Создаём базу данных
CREATE DATABASE IF NOT EXISTS iceberg_test;

-- Создаём Iceberg таблицу
CREATE TABLE IF NOT EXISTS iceberg_test.sales (
    order_id BIGINT,
    customer_name STRING,
    product STRING,
    amount DOUBLE,
    order_date STRING
) USING iceberg
LOCATION 's3a://warehouse/iceberg_test/sales';

-- Вставляем тестовые данные
INSERT INTO iceberg_test.sales VALUES 
(1, 'John Doe', 'Laptop', 999.99, '2024-01-15'),
(2, 'Jane Smith', 'Phone', 699.99, '2024-01-16'),
(3, 'Bob Wilson', 'Tablet', 449.99, '2024-01-17'),
(4, 'Alice Brown', 'Laptop', 999.99, '2024-01-18'),
(5, 'Charlie Davis', 'Phone', 699.99, '2024-01-19'),
(6, 'Eva Martinez', 'Tablet', 449.99, '2024-01-20');

-- Проверяем
SELECT * FROM iceberg_test.sales;
"

echo ""
echo "[2/2] Перезапускаем Hive Metastore для обновления метаданных..."

docker exec kylin5 bash -c "pkill -f HiveMetaStore; sleep 2; /opt/apache-hive-3.1.3-bin/bin/start-hivemetastore.sh"

sleep 5

echo ""
echo "=========================================="
echo "✅ Iceberg таблица создана!"
echo "=========================================="
echo ""
echo "Следующие шаги:"
echo ""
echo "1. Откройте Kylin UI: http://localhost:7070/kylin"
echo "2. Перейдите в Data Asset → Data Source"
echo "3. Нажмите Refresh"
echo "4. Разверните базу ICEBERG_TEST"
echo "5. Выберите таблицу SALES и нажмите Load"
echo "6. Создайте модель с dimensions и measures"
echo ""
