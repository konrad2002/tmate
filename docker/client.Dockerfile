# Local build of tmate-client-web from source (the CI Dockerfile in tmate-client-web/ expects a prebuilt dist/).
FROM node:22-alpine AS build
WORKDIR /src
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY . .
# "test" environment: API at http://localhost:8085/api/v1/
ARG NG_CONFIGURATION=test
RUN npx ng build --configuration ${NG_CONFIGURATION}

FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /src/dist/tmate-web-client/browser /usr/share/nginx/html
COPY public/favicon /usr/share/nginx/html/
RUN date > /usr/share/nginx/html/release.txt && echo local > /usr/share/nginx/html/version.txt
EXPOSE 80
