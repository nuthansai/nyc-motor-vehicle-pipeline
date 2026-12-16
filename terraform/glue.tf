resource "aws_glue_catalog_database" "nyc_db" {
  name = "nyc_motor_vehicle_pipeline_db"
}

locals {
  tables = {
    weather = {
      s3_prefix = "raw/nyc_traffic_data/weather/"
      columns = [
        { name = "latitude",                      type = "double" },
        { name = "longitude",                     type = "double" },
        { name = "generationtime_ms",             type = "double" },
        { name = "utc_offset_seconds",            type = "bigint" },
        { name = "timezone",                      type = "string" },
        { name = "timezone_abbreviation",         type = "string" },
        { name = "elevation",                     type = "double" },
        { name = "borough",                       type = "string" },
        { name = "ingested_at",                   type = "timestamp" },
        { name = "hourly_temperature_2m",         type = "double" },
        { name = "hourly_time",                   type = "timestamp" },
        { name = "hourly_snow_depth",             type = "double" },
        { name = "hourly_dew_point_2m",           type = "double" },
        { name = "hourly_snowfall",               type = "double" },
        { name = "hourly_wind_gusts_10m",         type = "double" },
        { name = "hourly_precipitation",          type = "double" },
        { name = "hourly_weather_code",           type = "bigint" },
        { name = "hourly_units__time",            type = "string" },
        { name = "hourly_units__temperature_2m",  type = "string" },
        { name = "hourly_units__snow_depth",      type = "string" },
        { name = "hourly_units__dew_point_2m",    type = "string" },
        { name = "hourly_units__snowfall",        type = "string" },
        { name = "hourly_units__precipitation",   type = "string" },
        { name = "hourly_units__wind_gusts_10m",  type = "string" },
        { name = "hourly_units__weather_code",    type = "string" },
        { name = "_dlt_load_id",                  type = "string" },
        { name = "_dlt_id",                       type = "string" }
      ]
    }

    mvc = {
      s3_prefix = "raw/nyc_traffic_data/mvc/"
      columns = [
        { name = "number_of_persons_injured",     type = "bigint" },
        { name = "number_of_persons_killed",      type = "bigint" },
        { name = "number_of_pedestrians_injured", type = "bigint" },
        { name = "number_of_pedestrians_killed",  type = "bigint" },
        { name = "number_of_cyclist_injured",     type = "bigint" },
        { name = "number_of_cyclist_killed",      type = "bigint" },
        { name = "number_of_motorist_injured",    type = "bigint" },
        { name = "number_of_motorist_killed",     type = "bigint" },
        { name = "latitude",                      type = "double" },
        { name = "longitude",                     type = "double" },
        { name = "crash_time",                    type = "string" },
        { name = "crash_date",                    type = "timestamp" },
        { name = "borough",                       type = "string" },
        { name = "zip_code",                      type = "string" },
        { name = "on_street_name",                type = "string" },
        { name = "cross_street_name",             type = "string" },
        { name = "contributing_factor_vehicle_1", type = "string" },
        { name = "contributing_factor_vehicle_2", type = "string" },
        { name = "collision_id",                  type = "string" },
        { name = "vehicle_type_code_1",           type = "string" },
        { name = "vehicle_type_code_2",           type = "string" },
        { name = "ingested_at",                   type = "timestamp" },
        { name = "_dlt_load_id",                  type = "string" },
        { name = "_dlt_id",                       type = "string" },
        { name = "off_street_name",               type = "string" },
        { name = "contributing_factor_vehicle_3", type = "string" },
        { name = "contributing_factor_vehicle_4", type = "string" },
        { name = "vehicle_type_code_3",           type = "string" },
        { name = "vehicle_type_code_4",           type = "string" },
        { name = "contributing_factor_vehicle_5", type = "string" },
        { name = "vehicle_type_code_5",           type = "string" }
      ]
    }
  }
}

resource "aws_glue_catalog_table" "nyc_tables" {
  for_each      = local.tables
  name          = each.key
  database_name = aws_glue_catalog_database.nyc_db.name
  table_type    = "EXTERNAL_TABLE"

  parameters = {
    "classification" = "parquet"
  }

  storage_descriptor {
    location      = "s3://${var.s3_bucket_name}/${each.value.s3_prefix}"
    input_format  = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat"

    ser_de_info {
      name                  = "parquet-serde"
      serialization_library = "org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe"
    }

    dynamic "columns" {
      for_each = each.value.columns
      content {
        name = columns.value.name
        type = columns.value.type
      }
    }
  }
}
