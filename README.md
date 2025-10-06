Based on the 5G-SA deployment from https://github.com/herlesupreeth/docker_open5gs/

Builds open5gs against custom curl and openssl versions that support PQC

## Workflow:
### Images

The following docker images have to be built first or can be pulled from pre-built sources

1. MongoDB version 4.4, which can directly be pulled with docker (versions 5.x and above do not work immediately as they require AVX support)

2. Open5GS, which can be built from the Dockerfiles in /base (clones from a fork of the original repo, use commit SHA to fix KEM)

3. UERANSIM, which can be built from the Dockerfile in /ueransim (clones from a fork of the original repo to enable logging timestamps)

### .env
Environment variables in .env include
- IP addresses of all containers (NFs, gNB, UE)
- Network config parameters (MCC, MNC, subnets, etc)
- Single UE subscriber data 
- DSA (for certificates) and KEM (for open5gs image)

Where feasible, these variables are parsed into template configs during runtime and copied into containers

### Certificate generation
Upon fixing a DSA (for each expt., say) new certificates are generated (first for CA, then all NFs) by running
```
rm -r certs/
./gen-ca.sh
./gen-all.sh
```

### Adding subscribers to the database
There are a few scripts in mongodb/ to help with this. Start the mongodb container (with docker compose) and navigate to the folder to run the following

To add a single subscriber:
```
./add_subscriber.sh <IMSI> <K> <OPC>
```

To add multiple subscribers with incremental IMSIs but same K and OPc (though the logic is easily modified in the script)
```
./add_multiple.sh
```

To clear the whole open5gs database
```
./remove_all.sh
```

### Runtime
Each container is started with an entrypoint script that runs the respective service. 

The network function containers use supervisor for process management (this is to avoid the container stopping once the NF service stops, for cold starts)

First, start the 5G core and related services (MongoDB, WebUI):
```
docker compose up -d
```
Optionally, specify the components you want to be up

Then start and attach the gNB:
```
docker compose -f nr-gnb.yaml up -d
```

Then start and attach the UE (whose config is in .env):
```
docker compose -f nr-ue.yaml up -d
```

With a running ue container, one can start multiple (say 10) UEs with this command (UERANSIM increments the IMSIs by 1 for subsequent UEs):
```
docker exec ue /UERANSIM/build/nr-ue -n 10 -c /UERANSIM/config/ueransim-ue.yaml
```

By default, the registration time logs are appended to a log file in the UE container. After running all experiments (and before stopping the container), one can copy the logfile to the host with:
```
docker cp ue:/tmp/ue_times.log ue_logs/ue_times.log
```
Then, this script can parse the log file to calculate the average registration time from the log file
```
python3 parse_ue_times.py
```

### Additional utilities
Alternately, the full stack can be brought up by running:
```
./up.sh
```

Similarly, the full stack can be brought down by running:
```
./down.sh
```

Finally, this command puts down the whole stack, regenerates the certificates and starts a new stack according to the settings in .env. 
```
./reset_stack.sh
```


### TODO

- Clean up .env
- Clean up smf config, init and all 4g related utilities
- Automate choice of KEM when building open5gs image
- Separate/remove webui from open5gs image
