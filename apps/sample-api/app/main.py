import os
from fastapi import FastAPI, HTTPException
import boto3
from pydantic import BaseModel

app = FastAPI(title="sample-api")

TABLE_NAME = os.environ.get("DYNAMO_TABLE_NAME", "sample-api-dev")
REGION = os.environ.get("AWS_REGION", "eu-central-1")

dynamodb = boto3.resource("dynamodb", region_name=REGION)
table = dynamodb.Table(TABLE_NAME)


class Item(BaseModel):
    pk: str
    data: dict = {}


@app.get("/healthz")
def healthz():
    return {"status": "ok"}


@app.post("/items", status_code=201)
def create_item(item: Item):
    table.put_item(Item={"pk": item.pk, **item.data})
    return {"pk": item.pk}


@app.get("/items/{key}")
def get_item(key: str):
    response = table.get_item(Key={"pk": key})
    if "Item" not in response:
        raise HTTPException(status_code=404, detail="Item not found")
    return response["Item"]
