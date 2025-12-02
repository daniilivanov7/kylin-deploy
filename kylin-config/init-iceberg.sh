#!/bin/bash

# ============================================
# Скрипт инициализации Iceberg в Kylin
# Запускается внутри контейнера kylin5
# ============================================

set -e

echo "=========================================="
echo "Инициализация Iceberg в Kylin"
echo "=========================================="

# 1. Копируем Iceberg Runtime в нужные директории
echo "[1/4] Копируем Iceberg JAR файлы..."

cp /opt/apache-hive-3.1.3-bin/lib/iceberg-hive-runtime-1.7.1.jar \
   /home/kylin/apache-kylin-5.0.2-bin/spark/jars/

cp /opt/apache-hive-3.1.3-bin/lib/iceberg-hive-runtime-1.7.1.jar \
   /home/kylin/apache-kylin-5.0.2-bin/spark/hive_1_2_2/

# 2. Копируем AWS SDK в Hadoop
echo "[2/4] Копируем AWS SDK..."

cp /home/kylin/apache-kylin-5.0.2-bin/spark/jars/aws-java-sdk-bundle-1.11.271.jar \
   /opt/hadoop-3.2.4/share/hadoop/common/lib/

cp /home/kylin/apache-kylin-5.0.2-bin/spark/jars/hadoop-aws-2.10.1.jar \
   /opt/hadoop-3.2.4/share/hadoop/common/lib/

cp /home/kylin/apache-kylin-5.0.2-bin/spark/jars/aws-java-sdk-bundle-1.11.271.jar \
   /home/kylin/apache-kylin-5.0.2-bin/spark/hive_1_2_2/

cp /home/kylin/apache-kylin-5.0.2-bin/spark/jars/hadoop-aws-2.10.1.jar \
   /home/kylin/apache-kylin-5.0.2-bin/spark/hive_1_2_2/

# 3. Добавляем конфигурацию Iceberg в kylin.properties
echo "[3/4] Обновляем kylin.properties..."

cat /tmp/kylin.properties.append >> /home/kylin/apache-kylin-5.0.2-bin/conf/kylin.properties

# 4. Перезапускаем Hive Metastore
echo "[4/4] Перезапускаем Hive Metastore..."

pkill -f HiveMetaStore || true
sleep 2
/opt/apache-hive-3.1.3-bin/bin/start-hivemetastore.sh
sleep 10

echo "=========================================="
echo "✅ Iceberg инициализация завершена!"
echo "=========================================="
