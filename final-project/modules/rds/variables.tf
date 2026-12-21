# --- Тип бази даних ---

variable "name" {
  description = "Префікс імен усіх ресурсів модуля: інстансу або кластера, subnet group, security group, parameter group"
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,39}$", var.name)) && !endswith(var.name, "-") && !strcontains(var.name, "--")
    error_message = "Ім'я: до 40 символів, малі латинські літери, цифри й дефіси, починається з літери, без подвійного й кінцевого дефіса."
  }
}

variable "use_aurora" {
  description = "true — Aurora Cluster з writer (і readers за потреби); false — один звичайний інстанс RDS (aws_db_instance)"
  type        = bool
  default     = false
}

variable "engine" {
  description = "СУБД: postgres або mysql. Для Aurora модуль сам перетворює його на aurora-postgresql або aurora-mysql"
  type        = string
  default     = "postgres"

  validation {
    condition     = contains(["postgres", "mysql"], var.engine)
    error_message = "engine має бути postgres або mysql."
  }
}

variable "engine_version" {
  description = "Версія СУБД: мажорна (17, 8.0) — модуль візьме останню мінорну, або повна (17.6). null — 17 для postgres і 8.0 для mysql"
  type        = string
  default     = null
}

variable "instance_class" {
  description = "Клас інстансу. null — db.t3.micro для RDS і db.t4g.medium для Aurora. db.serverless вмикає Aurora Serverless v2"
  type        = string
  default     = null

  validation {
    condition     = var.instance_class == null || can(regex("^db\\.[a-z0-9.-]+$", var.instance_class))
    error_message = "Клас інстансу має виглядати як db.<тип>, наприклад db.t3.micro або db.serverless."
  }

  validation {
    condition     = var.instance_class != "db.serverless" || var.use_aurora
    error_message = "db.serverless доступний лише для Aurora (use_aurora = true)."
  }
}

variable "multi_az" {
  description = "Відмовостійкість: для RDS — standby-репліка в іншій AZ; для Aurora — щонайменше один reader, на який можна перемкнути writer"
  type        = bool
  default     = false
}

variable "aurora_replica_count" {
  description = "Кількість readers в Aurora-кластері, крім writer. Для RDS ігнорується"
  type        = number
  default     = 0

  validation {
    condition     = var.aurora_replica_count >= 0 && var.aurora_replica_count <= 15 && floor(var.aurora_replica_count) == var.aurora_replica_count
    error_message = "aurora_replica_count — ціле число від 0 до 15."
  }
}

variable "serverless_min_capacity" {
  description = "Мінімальна ємність Aurora Serverless v2 в ACU (діє лише з instance_class = db.serverless)"
  type        = number
  default     = 0.5
}

variable "serverless_max_capacity" {
  description = "Максимальна ємність Aurora Serverless v2 в ACU (діє лише з instance_class = db.serverless)"
  type        = number
  default     = 2

  validation {
    condition     = var.serverless_max_capacity >= var.serverless_min_capacity
    error_message = "serverless_max_capacity має бути не меншим за serverless_min_capacity."
  }
}

# --- Облікові дані та база ---

variable "db_name" {
  description = "Назва бази даних, яку буде створено разом з інстансом або кластером"
  type        = string
  default     = "appdb"

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,62}$", var.db_name))
    error_message = "db_name починається з літери й містить лише латинські літери, цифри та _ (до 63 символів)."
  }
}

variable "username" {
  description = "Ім'я головного користувача (master user)"
  type        = string
  default     = "dbadmin"

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9_]{0,15}$", var.username))
    error_message = "username починається з літери, містить лише латинські літери, цифри та _ (до 16 символів)."
  }
}

variable "password" {
  description = "Пароль головного користувача. null — модуль згенерує випадковий (див. output password)"
  type        = string
  default     = null
  sensitive   = true

  validation {
    condition     = var.password == null || (length(coalesce(var.password, "x")) >= 8 && !can(regex("[/@\" ]", coalesce(var.password, "x"))))
    error_message = "Пароль: щонайменше 8 символів, без /, @, \" і пробілів."
  }
}

variable "port" {
  description = "Порт СУБД. null — 5432 для postgres і 3306 для mysql"
  type        = number
  default     = null
}

# --- Мережа ---

variable "vpc_id" {
  description = "ID VPC, у якій створюється security group бази"
  type        = string
}

variable "subnet_ids" {
  description = "Підмережі для DB Subnet Group (зазвичай приватні), щонайменше у двох зонах доступності"
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "DB Subnet Group потребує щонайменше двох підмереж у різних зонах доступності."
  }
}

variable "allowed_cidr_blocks" {
  description = "CIDR-блоки, яким відкрито порт бази (наприклад, CIDR VPC)"
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for c in var.allowed_cidr_blocks : can(cidrhost(c, 0))])
    error_message = "Кожен елемент allowed_cidr_blocks має бути коректним CIDR."
  }
}

variable "allowed_security_group_ids" {
  description = "Security groups, яким відкрито порт бази (наприклад, SG нод EKS)"
  type        = list(string)
  default     = []
}

variable "publicly_accessible" {
  description = "Чи видавати базі публічну IP-адресу. Працює лише з публічними підмережами"
  type        = bool
  default     = false
}

# --- Сховище (лише RDS; Aurora масштабує сховище сама) ---

variable "allocated_storage" {
  description = "Розмір диска RDS у ГБ"
  type        = number
  default     = 20

  validation {
    condition     = var.allocated_storage >= 20
    error_message = "Мінімальний розмір диска RDS — 20 ГБ."
  }
}

variable "max_allocated_storage" {
  description = "Межа автоматичного збільшення диска RDS у ГБ. null — автомасштабування вимкнено"
  type        = number
  default     = null
}

variable "storage_type" {
  description = "Тип диска RDS: gp2, gp3, io1, io2"
  type        = string
  default     = "gp3"

  validation {
    condition     = contains(["gp2", "gp3", "io1", "io2"], var.storage_type)
    error_message = "storage_type: gp2, gp3, io1 або io2."
  }
}

variable "storage_encrypted" {
  description = "Шифрувати сховище ключем KMS за замовчуванням (і для RDS, і для Aurora)"
  type        = bool
  default     = true
}

# --- Обслуговування ---

variable "backup_retention_period" {
  description = "Скільки днів зберігати автоматичні бекапи (1–35)"
  type        = number
  default     = 1

  validation {
    condition     = var.backup_retention_period >= 1 && var.backup_retention_period <= 35
    error_message = "backup_retention_period — від 1 до 35 днів."
  }
}

variable "deletion_protection" {
  description = "Захист від видалення. Для продакшну — true"
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Не робити фінальний снапшот під час видалення. Для продакшну — false"
  type        = bool
  default     = true
}

variable "apply_immediately" {
  description = "Застосовувати зміни одразу, а не у вікно обслуговування"
  type        = bool
  default     = true
}

# --- Parameter Group ---

variable "parameter_group_family" {
  description = "Сімейство parameter group (postgres17, aurora-mysql8.0 тощо). null — визначається автоматично за engine і версією"
  type        = string
  default     = null
}

variable "parameters" {
  description = "Параметри СУБД, що додаються до базових або перевизначають їх (max_connections, log_statement, work_mem для PostgreSQL)"
  type        = map(string)
  default     = {}
}

variable "cluster_parameters" {
  description = "Параметри рівня кластера для Aurora (cluster parameter group), наприклад rds.force_ssl. Для RDS ігнорується"
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Теги для всіх ресурсів модуля"
  type        = map(string)
  default     = {}
}
