# Модуль `rds` · RDS або Aurora одним прапором

Модуль створює базу даних PostgreSQL або MySQL в AWS. Тип бази задає прапор `use_aurora`:

| `use_aurora` | Що створюється |
| --- | --- |
| `false` (за замовчуванням) | Один інстанс `aws_db_instance` (звичайний RDS), за потреби Multi-AZ |
| `true` | `aws_rds_cluster` (Aurora) + інстанс-writer `aws_rds_cluster_instance`, за потреби readers |

В обох випадках модуль сам створює:

- **DB Subnet Group** (`aws_db_subnet_group`) з переданих підмереж;
- **Security Group** (`aws_security_group`), що відкриває лише порт бази для заданих CIDR і security groups;
- **Parameter Group** (`aws_db_parameter_group`) для обраного engine і версії з базовими параметрами `max_connections`, `log_statement`, `work_mem`. Для Aurora додатково створюється **cluster parameter group** (`aws_rds_cluster_parameter_group`).

Сімейство parameter group (`postgres17`, `aurora-postgresql17`, `mysql8.0`…) і точну версію модуль визначає сам через data source `aws_rds_engine_version`. Тому, щоб перейти з RDS на Aurora або з PostgreSQL на MySQL, досить змінити одну змінну.

## Файли

| Файл | Вміст |
| --- | --- |
| `shared.tf` | Обчислення (`locals`), пошук версії, пароль, DB Subnet Group, Security Group і правила, DB Parameter Group |
| `rds.tf` | `aws_db_instance` — створюється при `use_aurora = false` |
| `aurora.tf` | Cluster parameter group, `aws_rds_cluster`, writer і readers — створюються при `use_aurora = true` |
| `variables.tf` | Усі змінні з типами, описами, значеннями за замовчуванням і перевірками |
| `outputs.tf` | Адреси, порт, облікові дані, ID ресурсів |
| `tests/rds.tftest.hcl` | `terraform test` з mock-провайдером: перевіряє обидва режими без доступу до AWS |

## Приклад використання

Мінімальний виклик: PostgreSQL 17 на `db.t3.micro` у приватних підмережах, доступ лише зсередини VPC.

```hcl
module "rds" {
  source = "./modules/rds"

  name       = "myapp-db"
  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  allowed_cidr_blocks = ["10.0.0.0/16"]
}
```

Повніший приклад: Aurora PostgreSQL з reader, власні параметри й доступ із security group застосунку.

```hcl
module "rds" {
  source = "./modules/rds"

  name           = "myapp-db"
  use_aurora     = true
  engine         = "postgres"
  engine_version = "17"
  instance_class = "db.r6g.large"
  multi_az       = true # для Aurora — один reader для failover

  db_name  = "myapp"
  username = "myapp"
  # password не задано — модуль згенерує його й віддасть в output password

  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnets
  allowed_security_group_ids = [aws_security_group.app.id]

  parameters = {
    max_connections = "500"
    log_statement   = "mod"
    work_mem        = "16384"
  }

  cluster_parameters = {
    "rds.force_ssl" = "1"
  }

  backup_retention_period = 7
  deletion_protection     = true
  skip_final_snapshot     = false

  tags = {
    Environment = "prod"
  }
}
```

Підключення застосунку до бази:

```hcl
DATABASE_HOST = module.rds.endpoint
DATABASE_PORT = module.rds.port
DATABASE_NAME = module.rds.db_name
DATABASE_USER = module.rds.username
DATABASE_PASS = module.rds.password # sensitive
```

## Змінні

### Тип бази

| Змінна | Тип | За замовчуванням | Опис |
| --- | --- | --- | --- |
| `name` | `string` | — (обов'язкова) | Префікс імен усіх ресурсів. До 40 символів: малі літери, цифри, дефіси. Стає ідентифікатором інстансу або кластера. |
| `use_aurora` | `bool` | `false` | `true` — Aurora Cluster з writer, `false` — один інстанс RDS. |
| `engine` | `string` | `"postgres"` | `postgres` або `mysql`. Для Aurora модуль сам підставляє `aurora-postgresql` або `aurora-mysql`. |
| `engine_version` | `string` | `null` | Мажорна (`17`, `8.0`) або повна (`17.6`) версія. `null` означає `17` для postgres і `8.0` для mysql. Для мажорної версії береться остання мінорна. |
| `instance_class` | `string` | `null` | Клас інстансу. `null` означає `db.t3.micro` для RDS (входить у Free Tier) і `db.t4g.medium` для Aurora (найменший клас Aurora). `db.serverless` вмикає Aurora Serverless v2. |
| `multi_az` | `bool` | `false` | RDS: standby-репліка в іншій зоні доступності. Aurora: щонайменше один reader, на який перемикається writer у разі збою. |
| `aurora_replica_count` | `number` | `0` | Кількість readers в Aurora, крім writer (0–15). Для RDS ігнорується. |
| `serverless_min_capacity` | `number` | `0.5` | Мінімум ACU для Aurora Serverless v2. |
| `serverless_max_capacity` | `number` | `2` | Максимум ACU для Aurora Serverless v2. |

### База й облікові дані

| Змінна | Тип | За замовчуванням | Опис |
| --- | --- | --- | --- |
| `db_name` | `string` | `"appdb"` | Назва бази, яку буде створено. Літери, цифри, `_`, починається з літери. |
| `username` | `string` | `"dbadmin"` | Головний користувач (до 16 символів). |
| `password` | `string` (sensitive) | `null` | Пароль головного користувача. `null` — модуль згенерує 24-символьний пароль. Не можна використовувати `/`, `@`, `"` і пробіл. |
| `port` | `number` | `null` | Порт. `null` — 5432 для postgres, 3306 для mysql. |

### Мережа

| Змінна | Тип | За замовчуванням | Опис |
| --- | --- | --- | --- |
| `vpc_id` | `string` | — (обов'язкова) | VPC, у якій створюється security group. |
| `subnet_ids` | `list(string)` | — (обов'язкова) | Підмережі для DB Subnet Group, щонайменше дві в різних AZ. Зазвичай приватні. |
| `allowed_cidr_blocks` | `list(string)` | `[]` | CIDR, яким відкрито порт бази. |
| `allowed_security_group_ids` | `list(string)` | `[]` | Security groups, яким відкрито порт бази. |
| `publicly_accessible` | `bool` | `false` | Публічна IP-адреса бази. Має сенс лише з публічними підмережами. |

### Сховище (лише RDS)

Aurora масштабує сховище сама, тому ці змінні на неї не впливають, крім `storage_encrypted`.

| Змінна | Тип | За замовчуванням | Опис |
| --- | --- | --- | --- |
| `allocated_storage` | `number` | `20` | Розмір диска в ГБ (мінімум 20). |
| `max_allocated_storage` | `number` | `null` | Межа автоматичного збільшення диска; `null` — без автомасштабування. |
| `storage_type` | `string` | `"gp3"` | `gp2`, `gp3`, `io1` або `io2`. |
| `storage_encrypted` | `bool` | `true` | Шифрування сховища (RDS і Aurora). |

### Обслуговування

| Змінна | Тип | За замовчуванням | Опис |
| --- | --- | --- | --- |
| `backup_retention_period` | `number` | `1` | Скільки днів зберігати автоматичні бекапи (1–35). |
| `deletion_protection` | `bool` | `false` | Захист від видалення. Для продакшну — `true`. |
| `skip_final_snapshot` | `bool` | `true` | Не робити фінальний снапшот під час видалення. Для продакшну — `false`; снапшот матиме ім'я `<name>-final`. |
| `apply_immediately` | `bool` | `true` | Застосовувати зміни одразу, а не у вікно обслуговування. |

### Параметри СУБД

| Змінна | Тип | За замовчуванням | Опис |
| --- | --- | --- | --- |
| `parameter_group_family` | `string` | `null` | Сімейство parameter group. `null` — визначається автоматично за engine і версією. |
| `parameters` | `map(string)` | `{}` | Параметри DB parameter group. Додаються до базових або перевизначають їх. |
| `cluster_parameters` | `map(string)` | `{}` | Параметри cluster parameter group (лише Aurora), наприклад `rds.force_ssl`. |
| `tags` | `map(string)` | `{}` | Теги для всіх ресурсів. |

Базові параметри DB parameter group:

| PostgreSQL / Aurora PostgreSQL | Значення | MySQL / Aurora MySQL | Значення |
| --- | --- | --- | --- |
| `max_connections` | `100` | `max_connections` | `100` |
| `log_statement` | `ddl` | `slow_query_log` | `1` |
| `work_mem` | `4096` (КБ) | `sort_buffer_size` | `262144` (байт) |

У MySQL немає параметрів `log_statement` і `work_mem`, тому замість них беруться найближчі аналоги. Статичні параметри PostgreSQL (`max_connections`, `shared_buffers` тощо) модуль застосовує з `apply_method = "pending-reboot"`, решту — з `immediate`.

## Виводи

| Вивід | Опис |
| --- | --- |
| `type` | `rds` або `aurora` |
| `identifier`, `arn` | Ідентифікатор і ARN інстансу RDS або кластера Aurora |
| `endpoint` | Адреса для запису (writer endpoint Aurora або адреса RDS) |
| `reader_endpoint` | Адреса для читання (reader endpoint Aurora; для RDS — та сама адреса) |
| `port`, `db_name`, `username`, `password` (sensitive) | Дані для підключення |
| `engine`, `engine_version`, `instance_class` | Engine, точна версія від AWS і клас інстансу |
| `security_group_id`, `subnet_group_name` | Мережеві ресурси |
| `parameter_group_name`, `cluster_parameter_group_name` | Parameter groups |
| `aurora_instance_ids` | Інстанси Aurora: спочатку writer, потім readers |

## Як змінити базу

| Що потрібно | Що змінити |
| --- | --- |
| RDS → Aurora | `use_aurora = true`. Клас за замовчуванням стане `db.t4g.medium`. |
| Aurora → RDS | `use_aurora = false` |
| PostgreSQL → MySQL | `engine = "mysql"`. Порт, сімейство parameter group і базові параметри зміняться самі. |
| Інша версія | `engine_version = "16"` (остання 16.x) або `"16.10"` (точна). |
| Інший клас інстансу | `instance_class = "db.t4g.small"` для RDS або `"db.r6g.large"` для Aurora. |
| Aurora Serverless v2 | `use_aurora = true`, `instance_class = "db.serverless"`, за потреби `serverless_min_capacity` / `serverless_max_capacity`. |
| Відмовостійкість | `multi_az = true`. Для RDS це standby в іншій AZ, для Aurora — reader. Більше readers: `aurora_replica_count`. |
| Свої параметри | `parameters = { max_connections = "300" }`, для кластера Aurora — `cluster_parameters`. |
| Продакшн-захист | `deletion_protection = true`, `skip_final_snapshot = false`, `backup_retention_period = 7`. |

Що відбувається при зміні:

- **`use_aurora`**: Terraform видаляє інстанс RDS і створює кластер (або навпаки). Дані не переносяться. Subnet group і security group лишаються ті самі, а parameter group пересоздається з новим сімейством.
- **`engine`**: база пересоздається.
- **`instance_class`, параметри, `multi_az`, `aurora_replica_count`**: зміни застосовуються на місці.
- **`engine_version`**: нова мінорна версія встановлюється на місці з коротким простоєм. Мажорне оновлення (наприклад, 16 → 17) AWS дозволяє лише з `allow_major_version_upgrade`, якого модуль не вмикає, тому для нього краще створити нову базу й перенести дані.

## Обмеження AWS Free plan

На акаунтах AWS із Free plan:

- RDS працює з `db.t3.micro` або `db.t4g.micro` і `backup_retention_period = 1`. Це значення модуля за замовчуванням.
- Aurora можна створити лише в режимі [express configuration](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/CHAP_GettingStartedAurora.AuroraPostgreSQL.ExpressConfig.html). Інакше AWS повертає `FreeTierRestrictionError: To use Aurora clusters with free plan accounts you need to set WithExpressConfiguration`. Провайдер Terraform AWS (перевірено 6.75) цього параметра не має, тому з `use_aurora = true` модуль потребує акаунта з платним планом.

## Перевірка без AWS

```sh
cd modules/rds
terraform init
terraform test   # 6 сценаріїв: RDS, Aurora, Aurora + reader, Serverless v2, MySQL, заборона db.serverless без Aurora
```
