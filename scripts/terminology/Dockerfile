# Scripts need Node Package Manager (npm) for download of FHIR packages which are NPM format; Alternate: Debian based Node JS image
FROM node:alpine@sha256:0b8e30cad39525bc7475b098af04fae90f37a981945a51bc129288087ec9129f

# Need bash (not part of alpine) to run the terminology scripts
# Upload scripts need jq and curl
RUN apk update && apk add --no-cache bash jq curl

WORKDIR /app

COPY . .

ENTRYPOINT ["bash", "/app/get-and-upload-terminology.sh"]
