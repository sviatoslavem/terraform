variable "public_key" {
  type        = string
  default = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQDhntBBLR54E5tMEUzHRtjA5RmOzhnp58wRxuA3gtOYwedmTisQRmrwXw5hFy8MqTp+HgcGPIoWnS3rftyVz6HoMZ/1RWIy9rTNQVL+TtLxAvpxzG9AM2T/jo6EAbpK7pLaIHhDgVDv9f8w1qc1S63AXDQMltK/Al/F8na/AsYAADW1h8yGU+yyEzUMQ7in83EbAKzyz7cmZKvXCAXQQ+j8jIZ4pc1jwvbUXx6ZZ9kg0h21XOHEN23AIV/645+XIK2sLCgg4G22xCEmkz7AkFQcqKFfFuXA5le+BXcLYgzx51PBDA/CIa8ngmri2eoGrmBuGGVSt1ZrC7DmdnmksDEf"
}

variable "my_ip" {
  type        = string
  default = "194.242.97.152/32"
}

variable "db_username" {
  type        = string
  default     = "admin"
}

variable "db_password" {
  type        = string
  sensitive   = true
  default     = "temp1234"
}