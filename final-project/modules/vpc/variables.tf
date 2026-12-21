variable "vpc_cidr_block" {
  description = "CIDR-блок VPC"
  type        = string
}

variable "public_subnets" {
  description = "CIDR-блоки публічних підмереж у порядку зон доступності"
  type        = list(string)
}

variable "private_subnets" {
  description = "CIDR-блоки приватних підмереж у порядку зон доступності"
  type        = list(string)
}

variable "availability_zones" {
  description = "Зони доступності для пар публічних і приватних підмереж"
  type        = list(string)

  validation {
    condition = (
      length(var.availability_zones) > 0 &&
      length(distinct(var.availability_zones)) == length(var.availability_zones) &&
      length(var.public_subnets) == length(var.availability_zones) &&
      length(var.private_subnets) == length(var.availability_zones)
    )
    error_message = "Укажіть хоча б одну зону доступності та по одній публічній і приватній підмережі для кожної унікальної зони."
  }
}

variable "vpc_name" {
  description = "Префікс імен ресурсів VPC"
  type        = string
}
