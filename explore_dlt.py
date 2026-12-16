import dlt
from dlt.pipeline.exceptions import PipelineStepFailed
from dlt.sources.helpers import requests
from datetime import datetime, timezone

from src.nyc_motor_vehicle_pipeline.config import MVC_APP_TOKEN, MVC_BASE_URL, OPEN_METEO_BASE_URL


def ingested_at(row):
    row['ingested_at'] = datetime.now(timezone.utc)
    return row

def remove_cols_mvc(crash):
    
    return {k: v for k, v in crash.items() 
           if k not in 
           (':id', ':version', ':created_at', ':updated_at', 'location')}

def rename_cols_mvc(crash):
    crash['vehicle_type_code_1'] = crash.pop('vehicle_type_code1', None)
    crash['vehicle_type_code_2'] = crash.pop('vehicle_type_code2', None)
    return crash

int_cols_mvc = [
    'number_of_persons_injured',
    'number_of_persons_killed',
    'number_of_pedestrians_injured',
    'number_of_pedestrians_killed',
    'number_of_cyclist_injured',
    'number_of_cyclist_killed',
    'number_of_motorist_injured',
    'number_of_motorist_killed'
    ]

double_cols_mvc = [
    'latitude',
    'longitude'
]

time_cols_mvc = ['crash_time']

columns_mvc = (
    {c: {"data_type": "bigint"} for c in int_cols_mvc}
    | {c: {"data_type": "double"} for c in double_cols_mvc}
    | {c: {"data_type": "time"} for c in time_cols_mvc}
)


@dlt.resource(write_disposition={'disposition':'merge', 'strategy': 'upsert'},
              columns= columns_mvc, # type: ignore
               primary_key='collision_id'
            )
def mvc():
    params={
            "query": "SELECT * WHERE crash_date >= '2025-10-01T00:00:00.000' AND crash_date < '2025-11-30T23:59:59.000'",
        }

    headers={
            "X-App-Token": MVC_APP_TOKEN
        }

    mvc_response = requests.get(MVC_BASE_URL, params=params, headers=headers) # type: ignore
    mvc_response.raise_for_status()
    
    yield mvc_response.json()


BOROUGHS = ["MANHATTAN", "BROOKLYN", "QUEENS", "BRONX", "STATEN ISLAND"]

def borough_weather(location):
    idx = location.get("location_id", 0)
    location["borough"] = BOROUGHS[idx]
    return location


def hourly_weather(location):

    meta = {k: v for k, v in location.items() if k not in ['hourly','location_id']} # removed locatio_id column

    location['hourly']['hourly_temperature_2m'] = location['hourly'].pop('temperature_2m', None)
    location['hourly']['hourly_time'] = location['hourly'].pop('time', None)
    location['hourly']['hourly_rain'] = location['hourly'].pop('rain', None)
    location['hourly']['hourly_snowfall'] = location['hourly'].pop('snowfall', None)
    location['hourly']['hourly_wind_gusts_10m'] = location['hourly'].pop('wind_gusts_10m', None)
    location['hourly']['hourly_precipitation'] = location['hourly'].pop('precipitation', None)
    location['hourly']['hourly_weather_code'] = location['hourly'].pop('weather_code', None)

    hourly = location['hourly']
    keys = list(hourly)
    for values in zip(*hourly.values()):
        yield {**meta, **dict(zip(keys, values))}


@dlt.resource(write_disposition={'disposition':'append', 'strategy':'upsert'}, primary_key=('borough', 'hourly_time'))
def weather():
    params = {
        "latitude": [40.7831, 40.6782, 40.7282, 40.8448, 40.5795],
        "longitude": [-73.9712, -73.9442, -73.7949, -73.8648, -74.1502],
        "start_date": "2025-10-01",
        "end_date": "2025-11-30",
        "hourly": ["temperature_2m", "snow_depth", "dew_point_2m", "snowfall", "precipitation", "wind_gusts_10m", "weather_code"]
    }

    weather_response = requests.get(OPEN_METEO_BASE_URL, params=params)
    weather_response.raise_for_status()

    yield weather_response.json()


@dlt.source
def my_api_source():
    return [mvc, weather]

pipeline = dlt.pipeline(
    pipeline_name='mvc_test',
    destination='filesystem',
    dataset_name='nyc_traffic_data'
)

source = my_api_source()

source.mvc.add_map(remove_cols_mvc).add_map(rename_cols_mvc).add_map(ingested_at)
source.weather.add_map(borough_weather).add_map(ingested_at).add_yield_map(hourly_weather)

try:
    load_info = pipeline.run(source, loader_file_format='parquet')
    print(load_info)
except PipelineStepFailed as step_failed:
    print(step_failed.step, step_failed.step_info)
    raise