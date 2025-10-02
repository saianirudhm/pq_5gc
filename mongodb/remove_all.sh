docker exec mongo mongo --quiet --eval '
db.getSiblingDB("open5gs").subscribers.deleteMany({});
print("All subscribers deleted");
'
