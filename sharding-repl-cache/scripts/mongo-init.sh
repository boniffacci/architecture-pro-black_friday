#!/usr/bin/env bash
set -e

echo "Ожидание запуска контейнеров..."
sleep 10

# Инициализация конфиг-сервера (3 узла)
docker compose exec -T configsvr1 mongosh --port 27019 --quiet <<EOF
rs.initiate({
  _id: "configReplSet",
  configsvr: true,
  members: [
    {_id: 0, host: "configsvr1:27019"},
    {_id: 1, host: "configsvr2:27019"},
    {_id: 2, host: "configsvr3:27019"}
  ]
})
EOF

# Инициализация shard1 (3 реплики)
docker compose exec -T shard1a mongosh --port 27018 --quiet <<EOF
rs.initiate({
  _id: "shard1ReplSet",
  members: [
    {_id:0, host:"shard1a:27018"},
    {_id:1, host:"shard1b:27018"},
    {_id:2, host:"shard1c:27018"}
  ]
})
EOF

# Инициализация shard2 (3 реплики)
docker compose exec -T shard2a mongosh --port 27020 --quiet <<EOF
rs.initiate({
  _id: "shard2ReplSet",
  members: [
    {_id:0, host:"shard2a:27020"},
    {_id:1, host:"shard2b:27020"},
    {_id:2, host:"shard2c:27020"}
  ]
})
EOF

# Подключение шардов через mongos
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
sh.addShard("shard1ReplSet/shard1a:27018")
sh.addShard("shard2ReplSet/shard2a:27020")
sh.enableSharding("somedb")
sh.shardCollection("somedb.helloDoc",{_id:"hashed"})
EOF

# Вставка тестовых данных
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
use somedb
for (let i = 0; i < 1000; i++) {
  db.helloDoc.insertOne({
    n: i,
    name: "User" + i,
    age: Math.floor(Math.random() * 50) + 18
  })
}
EOF

# Проверка
echo "Общее количество документов:"
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
use somedb
print("Total docs: "+db.helloDoc.countDocuments())
EOF

echo "Распределение документов по шардам:"
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
use somedb
db.helloDoc.getShardDistribution()
EOF

echo "Проверка реплик:"
docker compose exec -T shard1a mongosh --port 27018 --quiet <<EOF
rs.status()
EOF

docker compose exec -T shard2a mongosh --port 27020 --quiet <<EOF
rs.status()
EOF

echo "Проверка подключения к Redis:"
docker compose exec -T redis redis-cli ping
