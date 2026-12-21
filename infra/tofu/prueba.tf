output "nonexistent_test" {
  value = aws_instance.does_not_exist.id
}
