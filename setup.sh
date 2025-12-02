#!/bin/bash

# ============================================
# Kylin 5 + Mondrian + Iceberg: Скрипт инициализации
# ============================================

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MONDRIAN_DIR="$SCRIPT_DIR/mondrian"
KYLIN_CONFIG_DIR="$SCRIPT_DIR/kylin-config"

echo "=========================================="
echo "Kylin 5 + Mondrian + Iceberg"
echo "Подготовка окружения"
echo "=========================================="

# Создаём директории
mkdir -p "$MONDRIAN_DIR/xmondrian/WEB-INF/lib"
mkdir -p "$MONDRIAN_DIR/xmondrian/WEB-INF/schema"
mkdir -p "$KYLIN_CONFIG_DIR"

# --------------------------------------------
# 1. Скачиваем Iceberg Hive Runtime
# --------------------------------------------
echo ""
echo "[1/6] Скачиваем Iceberg Hive Runtime 1.7.1..."

if [ ! -f "$KYLIN_CONFIG_DIR/iceberg-hive-runtime-1.7.1.jar" ]; then
    wget -q --show-progress -O "$KYLIN_CONFIG_DIR/iceberg-hive-runtime-1.7.1.jar" \
        "https://repo1.maven.org/maven2/org/apache/iceberg/iceberg-hive-runtime/1.7.1/iceberg-hive-runtime-1.7.1.jar"
else
    echo "      Iceberg Runtime уже скачан, пропускаем..."
fi

# --------------------------------------------
# 2. Скачиваем XMondrian WAR
# --------------------------------------------
echo ""
echo "[2/6] Скачиваем XMondrian..."

if [ ! -f "$MONDRIAN_DIR/xmondrian-base.war" ]; then
    wget -q --show-progress -O "$MONDRIAN_DIR/xmondrian-base.war" \
        "https://github.com/rpbouman/xmondrian/raw/master/dist/xmondrian.war"
else
    echo "      XMondrian уже скачан, пропускаем..."
fi

# Распаковываем
echo "      Распаковываем WAR..."
cd "$MONDRIAN_DIR/xmondrian"
jar -xf "$MONDRIAN_DIR/xmondrian-base.war" 2>/dev/null || \
    python3 -c "import zipfile; zipfile.ZipFile('$MONDRIAN_DIR/xmondrian-base.war').extractall('.')"

# --------------------------------------------
# 3. Скачиваем Kylin JDBC драйвер
# --------------------------------------------
echo ""
echo "[3/6] Скачиваем Kylin JDBC драйвер..."

if [ ! -f "$MONDRIAN_DIR/xmondrian/WEB-INF/lib/kylin-jdbc.jar" ]; then
    wget -q --show-progress -O "$MONDRIAN_DIR/xmondrian/WEB-INF/lib/kylin-jdbc.jar" \
        "https://repo1.maven.org/maven2/org/apache/kylin/kylin-jdbc/5.0.0/kylin-jdbc-5.0.0.jar"
else
    echo "      JDBC драйвер уже скачан, пропускаем..."
fi

# --------------------------------------------
# 4. Скачиваем JAXB зависимости (для Java 11+)
# --------------------------------------------
echo ""
echo "[4/6] Скачиваем JAXB зависимости..."

JAXB_JARS=(
    "jaxb-api.jar|https://repo1.maven.org/maven2/javax/xml/bind/jaxb-api/2.3.1/jaxb-api-2.3.1.jar"
    "jaxb-impl.jar|https://repo1.maven.org/maven2/com/sun/xml/bind/jaxb-impl/2.3.1/jaxb-impl-2.3.1.jar"
    "jaxb-core.jar|https://repo1.maven.org/maven2/com/sun/xml/bind/jaxb-core/2.3.0.1/jaxb-core-2.3.0.1.jar"
    "activation.jar|https://repo1.maven.org/maven2/javax/activation/activation/1.1.1/activation-1.1.1.jar"
)

for jar_info in "${JAXB_JARS[@]}"; do
    jar_name="${jar_info%%|*}"
    jar_url="${jar_info##*|}"
    
    if [ ! -f "$MONDRIAN_DIR/xmondrian/WEB-INF/lib/$jar_name" ]; then
        echo "      Скачиваем $jar_name..."
        wget -q --show-progress -O "$MONDRIAN_DIR/xmondrian/WEB-INF/lib/$jar_name" "$jar_url"
    fi
done

# --------------------------------------------
# 5. Создаём Mondrian Schema
# --------------------------------------------
echo ""
echo "[5/6] Создаём Mondrian Schema..."

# Schema для SSB (тестовые данные Kylin)
cat > "$MONDRIAN_DIR/xmondrian/WEB-INF/schema/ssb_kylin.xml" << 'SCHEMA_EOF'
<?xml version="1.0"?>
<Schema name="SSB_Kylin">

  <Cube name="Sales" defaultMeasure="Revenue">
    <Table name="P_LINEORDER" schema="SSB"/>
    
    <!-- Time Dimension -->
    <Dimension name="Time" foreignKey="LO_ORDERDATE">
      <Hierarchy hasAll="true" allMemberName="All Time" primaryKey="D_DATEKEY">
        <Table name="DATES" schema="SSB"/>
        <Level name="Year" column="D_YEAR" type="Numeric"/>
        <Level name="Month" column="D_MONTH" type="String"/>
        <Level name="Day" column="D_DATEKEY" type="String"/>
      </Hierarchy>
    </Dimension>
    
    <!-- Customer Dimension -->
    <Dimension name="Customer" foreignKey="LO_CUSTKEY">
      <Hierarchy hasAll="true" allMemberName="All Customers" primaryKey="C_CUSTKEY">
        <Table name="CUSTOMER" schema="SSB"/>
        <Level name="Region" column="C_REGION" type="String"/>
        <Level name="Nation" column="C_NATION" type="String"/>
        <Level name="City" column="C_CITY" type="String"/>
        <Level name="Customer" column="C_NAME" type="String"/>
      </Hierarchy>
    </Dimension>
    
    <!-- Product Dimension -->
    <Dimension name="Product" foreignKey="LO_PARTKEY">
      <Hierarchy hasAll="true" allMemberName="All Products" primaryKey="P_PARTKEY">
        <Table name="PART" schema="SSB"/>
        <Level name="Manufacturer" column="P_MFGR" type="String"/>
        <Level name="Category" column="P_CATEGORY" type="String"/>
        <Level name="Brand" column="P_BRAND" type="String"/>
        <Level name="Product" column="P_NAME" type="String"/>
      </Hierarchy>
    </Dimension>
    
    <!-- Supplier Dimension -->
    <Dimension name="Supplier" foreignKey="LO_SUPPKEY">
      <Hierarchy hasAll="true" allMemberName="All Suppliers" primaryKey="S_SUPPKEY">
        <Table name="SUPPLIER" schema="SSB"/>
        <Level name="Region" column="S_REGION" type="String"/>
        <Level name="Nation" column="S_NATION" type="String"/>
        <Level name="City" column="S_CITY" type="String"/>
        <Level name="Supplier" column="S_NAME" type="String"/>
      </Hierarchy>
    </Dimension>
    
    <!-- Measures -->
    <Measure name="Revenue" column="LO_REVENUE" aggregator="sum" formatString="#,###"/>
    <Measure name="Supply Cost" column="LO_SUPPLYCOST" aggregator="sum" formatString="#,###"/>
    <Measure name="Quantity" column="LO_QUANTITY" aggregator="sum" formatString="#,###"/>
    <Measure name="Order Count" column="LO_ORDERKEY" aggregator="count" formatString="#,###"/>
    
    <!-- Calculated Measure -->
    <CalculatedMember name="Profit" dimension="Measures" 
      formula="[Measures].[Revenue] - [Measures].[Supply Cost]" 
      formatString="#,###"/>
    
  </Cube>

</Schema>
SCHEMA_EOF

# Schema для Iceberg таблицы
cat > "$MONDRIAN_DIR/xmondrian/WEB-INF/schema/iceberg_sales.xml" << 'SCHEMA_EOF'
<?xml version="1.0"?>
<Schema name="Iceberg_Sales">

  <Cube name="IcebergSales" defaultMeasure="Amount">
    <Table name="SALES" schema="ICEBERG_TEST"/>
    
    <!-- Customer Dimension -->
    <Dimension name="Customer">
      <Hierarchy hasAll="true" allMemberName="All Customers" primaryKey="CUSTOMER_NAME">
        <Level name="Customer" column="CUSTOMER_NAME" type="String"/>
      </Hierarchy>
    </Dimension>
    
    <!-- Product Dimension -->
    <Dimension name="Product">
      <Hierarchy hasAll="true" allMemberName="All Products" primaryKey="PRODUCT">
        <Level name="Product" column="PRODUCT" type="String"/>
      </Hierarchy>
    </Dimension>
    
    <!-- Time Dimension -->
    <Dimension name="Time">
      <Hierarchy hasAll="true" allMemberName="All Time" primaryKey="ORDER_DATE">
        <Level name="Date" column="ORDER_DATE" type="String"/>
      </Hierarchy>
    </Dimension>
    
    <!-- Order Dimension -->
    <Dimension name="Order">
      <Hierarchy hasAll="true" allMemberName="All Orders" primaryKey="ORDER_ID">
        <Level name="OrderID" column="ORDER_ID" type="Numeric"/>
      </Hierarchy>
    </Dimension>
    
    <!-- Measures -->
    <Measure name="Amount" column="AMOUNT" aggregator="sum" formatString="#,###.00"/>
    <Measure name="Order Count" column="ORDER_ID" aggregator="count" formatString="#,###"/>
    
  </Cube>

</Schema>
SCHEMA_EOF

echo "      Schema создана: ssb_kylin.xml, iceberg_sales.xml"

# --------------------------------------------
# 6. Создаём datasources.xml
# --------------------------------------------
echo ""
echo "[6/6] Создаём datasources.xml..."

KYLIN_PASSWORD="${KYLIN_PASSWORD:-KYLIN}"

cat > "$MONDRIAN_DIR/xmondrian/WEB-INF/datasources.xml" << DATASOURCES_EOF
<?xml version="1.0"?>
<DataSources>
  <DataSource>
    <DataSourceName>Kylin_OLAP</DataSourceName>
    <DataSourceDescription>Apache Kylin 5 OLAP Cubes</DataSourceDescription>
    <URL>http://localhost:8080/xmondrian/xmla</URL>
    <DataSourceInfo>Provider=mondrian;Jdbc=jdbc:kylin://kylin:7070/learn_kylin;JdbcDrivers=org.apache.kylin.jdbc.Driver;JdbcUser=ADMIN;JdbcPassword=${KYLIN_PASSWORD}</DataSourceInfo>
    <ProviderName>Mondrian</ProviderName>
    <ProviderType>MDP</ProviderType>
    <AuthenticationMode>Unauthenticated</AuthenticationMode>
    <Catalogs>
      <Catalog name="SSB">
        <Definition>/WEB-INF/schema/ssb_kylin.xml</Definition>
      </Catalog>
      <Catalog name="Iceberg">
        <Definition>/WEB-INF/schema/iceberg_sales.xml</Definition>
      </Catalog>
    </Catalogs>
  </DataSource>
</DataSources>
DATASOURCES_EOF

echo "      datasources.xml создан"

# --------------------------------------------
# 7. Собираем WAR файл
# --------------------------------------------
echo ""
echo "[7/7] Собираем WAR файл..."

cd "$MONDRIAN_DIR/xmondrian"
jar -cvf "$MONDRIAN_DIR/xmondrian.war" . > /dev/null 2>&1

echo "      WAR собран: mondrian/xmondrian.war"

# --------------------------------------------
# Готово!
# --------------------------------------------
echo ""
echo "=========================================="
echo "✅ Подготовка завершена!"
echo "=========================================="
echo ""
echo "Следующие шаги:"
echo ""
echo "1. Запустите контейнеры:"
echo "   docker-compose up -d"
echo ""
echo "2. Дождитесь запуска (5-7 минут):"
echo "   docker-compose logs -f"
echo ""
echo "3. Создайте MinIO bucket:"
echo "   docker exec minio mc alias set local http://localhost:9000 admin password123"
echo "   docker exec minio mc mb local/warehouse"
echo ""
echo "4. Инициализируйте Iceberg в Kylin:"
echo "   docker exec kylin5 bash /tmp/init-iceberg.sh"
echo ""
echo "5. Создайте Iceberg таблицу (см. README.md)"
echo ""
echo "URLs:"
echo "   - Kylin:    http://localhost:7070/kylin (ADMIN/KYLIN)"
echo "   - MinIO:    http://localhost:9001 (admin/password123)"
echo "   - Mondrian: http://localhost:8080/xmondrian/xmlash/"
echo ""
