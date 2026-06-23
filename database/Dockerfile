FROM postgres:15-alpine

# Set environment variables
ENV POSTGRES_DB=employeedb \
    POSTGRES_USER=dbuser

# Copy initialization script
COPY init-db.sh /docker-entrypoint-initdb.d/
RUN chmod +x /docker-entrypoint-initdb.d/init-db.sh

# Health check
HEALTHCHECK --interval=10s --timeout=5s --start-period=10s --retries=5 \
  CMD pg_isready -U dbuser -d employeedb

EXPOSE 5432
