output "database_name" {
  value = aws_glue_catalog_database.claims_db.name
}

output "crawler_name" {
  value = aws_glue_crawler.claims_crawler.name
}

output "table_name" {
  value = "claims_raw"
}
