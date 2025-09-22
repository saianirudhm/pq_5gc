Based on the 5G-SA deployment from https://github.com/herlesupreeth/docker_open5gs/

The following docker images have to be built first or can be pulled from pre-built sources

1. MongoDB version 4.4, which can directly be pulled with docker (versions 5.x and above do not work immediately as they require AVX support)

2. Open5GS, which can be built from the Dockerfile in /base

3. UERANSIM, which can be built from the Dockerfile in /ueransim


All IP addresses of services and other configuration related variables are set in .env, never directly in the config (.yml) files.
 

To start the 5G core and related services:
```
docker compose up -d
```

To start and attach the gNB:
```
docker compose -f nr-gnb.yaml up -d
```

To start and attach the UE:
```
docker compose -f nr-ue.yaml up -d
```

Alternately, the full stack can be brought up by running:
```
./up.sh
```

Similarly, the full stack can be brought down by running:
```
./down.sh
```

Finally, this command puts down the whole stack, regenerates the certificates and starts a new stack according to the settings in .env. 
It also simulates the experiment of connecting 100 UEs and recording the registration time (for now):
```
./reset_stack.sh
```


### TODO

- Clean up .env
- Clean up smf config, init and all 4g related utilities
- Manage instances of metrics servers for all NFs
- Automate choice of KEM when building open5gs image
- Make a clean way to populate mongodb automatically for large number of UEs

