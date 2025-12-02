# Kylin 5 + Mondrian + Iceberg: Docker Deployment

Быстрое развёртывание Apache Kylin 5 с Mondrian OLAP сервером и поддержкой Apache Iceberg через Docker Compose.

## Архитектура

```
┌────────────────┐      SOAP/XMLA       ┌─────────────────┐       JDBC        ┌─────────────────┐
│  Excel Pivot   │  ─────────────────→  │    Mondrian     │  ──────────────→  │   Apache Kylin  │
│  + XMLA Connect│      MDX запросы     │   (XMondrian)   │    SQL запросы    │      5.0.2      │
└────────────────┘                      └─────────────────┘                   └────────┬────────┘
                                                                                       │ Spark 3.3
                                                                              ┌────────▼────────┐
                                                                              │  Apache Iceberg │
                                                                              │     1.7.1       │
                                                                              └────────┬────────┘
                                                                                       │
                                                                              ┌────────▼────────┐
                                                                              │  MinIO (S3)     │
                                                                              └─────────────────┘
```

## Требования

- Docker 20.10+
- Docker Compose 2.0+
- 12GB+ свободной RAM
- wget, jar или python3 (для скрипта инициализации)

## Быстрый старт

```bash
# 1. Подготовка (скачивание зависимостей, сборка WAR)
chmod +x setup.sh
./setup.sh

# 2. Запуск контейнеров
docker-compose up -d

# 3. Ожидание запуска (5-7 минут)
docker-compose logs -f

# 4. Создание MinIO bucket
docker exec minio mc alias set local http://localhost:9000 admin password123
docker exec minio mc mb local/warehouse

# 5. Инициализация Iceberg в Kylin
docker exec kylin5 bash /tmp/init-iceberg.sh

# 6. Создание тестовой Iceberg таблицы
chmod +x create-iceberg-table.sh
./create-iceberg-table.sh
```

## Доступ к сервисам

| Сервис | URL | Логин/Пароль |
|--------|-----|--------------|
| Kylin Web UI | http://localhost:7070/kylin | ADMIN / KYLIN |
| MinIO Console | http://localhost:9001 | admin / password123 |
| Mondrian XMLA | http://localhost:8080/xmondrian/xmla | - |
| XMLAsh (веб-клиент) | http://localhost:8080/xmondrian/xmlash/ | - |
| YARN ResourceManager | http://localhost:8088 | - |
| HDFS NameNode | http://localhost:9870 | - |

## Создание модели в Kylin

После создания Iceberg таблицы:

1. Откройте http://localhost:7070/kylin
2. Войдите: ADMIN / KYLIN
3. Выберите проект `learn_kylin`
4. Перейдите в **Data Asset → Data Source**
5. Нажмите **Refresh**
6. Разверните базу `ICEBERG_TEST`
7. Выберите таблицу `SALES` → **Load**
8. Создайте модель:
   - **Dimensions:** CUSTOMER_NAME, PRODUCT, ORDER_DATE, ORDER_ID
   - **Measures:** COUNT_ALL, SUM(AMOUNT)

## Проверка работоспособности

### Проверка Kylin API

```bash
curl -u ADMIN:KYLIN "http://localhost:7070/kylin/api/projects"
```

### Проверка MinIO

```bash
docker exec minio mc ls local/warehouse/
```

### Тестовый MDX запрос к Iceberg

```bash
curl -X POST "http://localhost:8080/xmondrian/xmla" \
  -H "Content-Type: text/xml" \
  -d '<?xml version="1.0"?>
<SOAP-ENV:Envelope xmlns:SOAP-ENV="http://schemas.xmlsoap.org/soap/envelope/">
  <SOAP-ENV:Body>
    <Execute xmlns="urn:schemas-microsoft-com:xml-analysis">
      <Command>
        <Statement>
          SELECT [Measures].[Amount] ON COLUMNS,
                 [Product].[Product].Members ON ROWS
          FROM [IcebergSales]
        </Statement>
      </Command>
      <Properties>
        <PropertyList>
          <DataSourceInfo>Provider=mondrian; JdbcDrivers=org.apache.kylin.jdbc.Driver</DataSourceInfo>
          <Catalog>Iceberg</Catalog>
          <Format>Tabular</Format>
        </PropertyList>
      </Properties>
    </Execute>
  </SOAP-ENV:Body>
</SOAP-ENV:Envelope>'
```

## Управление контейнерами

```bash
# Запуск
docker-compose up -d

# Остановка
docker-compose down

# Логи всех сервисов
docker-compose logs -f

# Логи отдельного сервиса
docker-compose logs -f kylin
docker-compose logs -f mondrian
docker-compose logs -f minio

# Перезапуск Mondrian
docker-compose restart mondrian

# Полная очистка (включая volumes)
docker-compose down -v
```

## Подключение Excel

1. Установите [XMLA Connect](https://sourceforge.net/projects/xmlaconnect/)
2. В Excel: Data → Existing Connections → Browse for More → New Source → Other/Advanced
3. Выберите **XMLA Data Source**
4. Server: `http://<your-ip>:8080/xmondrian/xmla`
5. Catalog: `Iceberg` или `SSB`

## Структура проекта

```
kylin-mondrian-docker/
├── docker-compose.yml           # Docker Compose конфигурация
├── setup.sh                     # Скрипт подготовки окружения
├── create-iceberg-table.sh      # Скрипт создания Iceberg таблицы
├── README.md                    # Документация
├── kylin-config/                # Конфигурация Kylin
│   ├── core-site.xml            # Hadoop конфиг для S3
│   ├── kylin.properties.append  # Настройки Iceberg
│   ├── iceberg-hive-runtime-1.7.1.jar
│   └── init-iceberg.sh          # Скрипт инициализации
└── mondrian/                    # (создаётся setup.sh)
    ├── xmondrian.war            # Собранный WAR файл
    └── xmondrian/
        └── WEB-INF/
            ├── lib/             # JAR зависимости
            ├── schema/          # Mondrian схемы
            │   ├── ssb_kylin.xml
            │   └── iceberg_sales.xml
            └── datasources.xml
```

## Версии компонентов

| Компонент | Версия |
|-----------|--------|
| Apache Kylin | 5.0.2-GA |
| Apache Spark | 3.3.0-kylin |
| Apache Iceberg | 1.7.1 |
| Mondrian (XMondrian) | latest |
| Tomcat | 9-jdk11 |
| MinIO | latest |
| Kylin JDBC | 5.0.0 |

## Troubleshooting

### Kylin не запускается

```bash
docker-compose logs kylin
docker stats kylin5
```

### MinIO недоступен из Kylin

```bash
docker exec kylin5 curl -s http://minio:9000/minio/health/live
```

### Iceberg таблица не видна в Kylin

```bash
# Перезапустите Hive Metastore
docker exec kylin5 bash -c "pkill -f HiveMetaStore; /opt/apache-hive-3.1.3-bin/bin/start-hivemetastore.sh"

# В Kylin UI нажмите Refresh в Data Source
```

### Ошибка "No AWS Credentials"

Убедитесь, что `core-site.xml` корректно смонтирован:
```bash
docker exec kylin5 cat /opt/hadoop-3.2.4/etc/hadoop/core-site.xml | grep s3a
```

### MDX запрос возвращает ошибку

Используйте сокращённый DataSourceInfo:
```
Provider=mondrian; JdbcDrivers=org.apache.kylin.jdbc.Driver
```
