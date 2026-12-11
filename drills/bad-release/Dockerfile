# A release that is wrong in two ways at once, on top of a good image:
#   1. its migration renames a column the running version still uses
#   2. it listens on the wrong port, so the load balancer's health check never passes
ARG BASE
FROM ${BASE}
COPY 20261211120000_rename_completed_to_is_done.js ./migrations/
ENV PORT=5999
