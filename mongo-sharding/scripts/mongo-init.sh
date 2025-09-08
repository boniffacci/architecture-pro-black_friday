#!/bin/bash
set -e

echo "Ожидание запуска контейнеров..."
sleep 5

echo "Инициализация config server..."
docker compose exec -T configsvr mongosh --port 27019 --quiet <<EOF
rs.initiate({
  _id: "configReplSet",
  configsvr: true,
  members: [{ _id: 0, host: "configsvr:27019" }]
})
EOF

echo "Инициализация shard1..."
docker compose exec -T shard1 mongosh --port 27018 --quiet <<EOF
rs.initiate({
  _id: "shard1ReplSet",
  members: [{ _id: 0, host: "shard1:27018" }]
})
EOF

echo "Инициализация shard2..."
docker compose exec -T shard2 mongosh --port 27020 --quiet <<EOF
rs.initiate({
  _id: "shard2ReplSet",
  members: [{ _id: 0, host: "shard2:27020" }]
})
EOF

echo "Подключение шардов к mongos..."
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
sh.addShard("shard1ReplSet/shard1:27018")
sh.addShard("shard2ReplSet/shard2:27020")
sh.enableSharding("somedb")
sh.shardCollection("somedb.helloDoc", { _id: "hashed" })
EOF

echo "Заполнение коллекции somedb.helloDoc..."
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
use somedb
for (let i=0; i<1000; i++) { db.helloDoc.insertOne({n:i}) }
EOF

echo "Проверка количества документов..."
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
use somedb
print("Total docs: " + db.helloDoc.countDocuments())
EOF

echo "Распределение документов по шардам:"
docker compose exec -T mongos mongosh --port 27017 --quiet <<EOF
use somedb
db.helloDoc.getShardDistribution()
EOF

echo "🎉 Шардирование инициализировано!"