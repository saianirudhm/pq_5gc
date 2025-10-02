#!/bin/bash
# Usage: ./add_subscriber.sh <IMSI> <K> <OPC>
# Example: ./add_subscriber.sh 001010123456789 465B5CE8B199B49FAA5F0A2EE238A6BC E8ED289DEBA952E4283B54E88E6183CA

IMSI=$1
KI=$2
OPC=$3

if [ -z "$IMSI" ] || [ -z "$KI" ] || [ -z "$OPC" ]; then
  echo "Usage: $0 <IMSI> <K> <OPC>"
  exit 1
fi

docker exec mongo mongo --quiet --eval '
db = db.getSiblingDB("open5gs");
db.subscribers.insertOne({
    "_id": new ObjectId(),
    "schema_version": NumberInt(1),
    "imsi": "'"$IMSI"'",
    "msisdn": [],
    "imeisv": [],
    "mme_host": [],
    "mm_realm": [],
    "purge_flag": [],
    "slice": [
        {
            "sst": NumberInt(1),
            "default_indicator": true,
            "session": [
                {
                    "name" : "internet",
                    "type" : NumberInt(3),
                    "qos" : {
                        "index": NumberInt(9),
                        "arp": {
                            "priority_level" : NumberInt(8),
                            "pre_emption_capability": NumberInt(1),
                            "pre_emption_vulnerability": NumberInt(2)
                        }
                    },
                    "ambr": {
                        "downlink": { "value": NumberInt(1000000000), "unit": NumberInt(0)},
                        "uplink":   { "value": NumberInt(1000000000), "unit": NumberInt(0)}
                    },
                    "pcc_rule": [],
                    "_id": new ObjectId()
                }
            ],
            "_id": new ObjectId()
        }
    ],
    "security": {
        "k": "'"$KI"'",
        "op": null,
        "opc": "'"$OPC"'",
        "amf": "8000"
    },
    "ambr": {
        "downlink": { "value": NumberInt(1000000000), "unit": NumberInt(0)},
        "uplink":   { "value": NumberInt(1000000000), "unit": NumberInt(0)}
    },
    "access_restriction_data": 32,
    "network_access_mode": 0,
    "subscriber_status": 0,
    "operator_determined_barring": 0,
    "subscribed_rau_tau_timer": 12,
    "__v": 0
});
'



