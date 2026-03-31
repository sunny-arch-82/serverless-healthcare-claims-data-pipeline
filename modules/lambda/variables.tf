variable "function_name" { type = string }
variable "source_dir" { type = string }
variable "handler" { type = string }
variable "runtime" { type = string }
variable "timeout" { type = number }
variable "memory_size" { type = number }
variable "environment_variables" {
  type    = map(string)
  default = {}
}
variable "policy_json" { type = string }
variable "tags" { type = map(string) }
