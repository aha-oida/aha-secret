FROM ruby:4.0.10
LABEL authors="Wolfgang Hotwagner"

RUN apt-get update

RUN apt-get install -y sqlite3

RUN apt-get clean

ARG RACK_ENV=production
ARG BUNDLE_GEMFILE=Gemfile

ENV RACK_ENV=$RACK_ENV
ENV BUNDLE_GEMFILE=$BUNDLE_GEMFILE

RUN bundle config --global frozen 1
RUN bundle config set --local without 'development test'

WORKDIR /usr/src/app

COPY . .

# Generate VERSION file from git before bundle install
RUN chmod +x scripts/addbuildid.sh && ./scripts/addbuildid.sh || true

RUN bundle install

CMD ["bundle","exec","rake","migrateserv"]
