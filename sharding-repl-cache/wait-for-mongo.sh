#!/bin/sh
# wait-for-mongo.sh

HOST=$1
PORT=$2
shift 2

echo "Waiting for MongoDB at $HOST:$PORT..."

while ! nc -z $HOST $PORT; do
  sleep 1
done

echo "MongoDB is up! Starting command: $@"
exec "$@"