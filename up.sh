#!/bin/bash
set -e  # Exit if any command fails

echo "Starting main Docker Compose stack..."
docker compose up -d
echo "Waiting 10 seconds..."
sleep 10

echo "Starting NR + gNB stack..."
docker compose -f nr-gnb.yaml up -d
echo "Waiting 2 seconds..."
sleep 2

echo "Starting NR + UE stack..."
docker compose -f nr-ue.yaml up -d

echo "All stacks are up!"

