# ---- Stage 1: Build ----
FROM public.ecr.aws/amazonlinux/amazonlinux:2023 AS builder

RUN dnf update -y && \
    dnf install -y java-17-amazon-corretto-devel maven findutils tar gzip && \
    dnf clean all

WORKDIR /build

# Copy pom.xml first for dependency caching
COPY pom.xml .

# Set up Maven settings
RUN mkdir -p /root/.m2 && \
  echo '<?xml version="1.0" encoding="UTF-8"?>' > /root/.m2/settings.xml && \
  echo '<settings xmlns="http://maven.apache.org/SETTINGS/1.0.0"' >> /root/.m2/settings.xml && \
  echo '          xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"' >> /root/.m2/settings.xml && \
  echo '          xsi:schemaLocation="http://maven.apache.org/SETTINGS/1.0.0 http://maven.apache.org/xsd/settings-1.0.0.xsd">' >> /root/.m2/settings.xml && \
  echo '</settings>' >> /root/.m2/settings.xml

# Download dependencies
RUN mvn dependency:go-offline -B

# Copy source code
COPY src/ src/

# Build the WAR and remove any duplicate log4j-web JARs
RUN mvn package -DskipTests -B -T 1C && \
    cd /build/target && \
    mkdir -p war-fix && \
    cd war-fix && \
    jar -xf ../ROOT.war && \
    find WEB-INF/lib -name "log4j-web-*.jar" ! -name "log4j-web-2.17.2.jar" -delete && \
    jar -cf ../ROOT.war . && \
    cd /build/target && \
    rm -rf war-fix

# ---- Stage 2: Runtime ----
FROM public.ecr.aws/amazonlinux/amazonlinux:2023

RUN dnf update -y && \
    dnf install -y java-17-amazon-corretto findutils tar gzip shadow-utils && \
    dnf clean all

# Install Tomcat 9
ENV CATALINA_HOME=/opt/tomcat
ENV PATH=$CATALINA_HOME/bin:$PATH

RUN TOMCAT_VERSION=$(curl -fsSL "https://dlcdn.apache.org/tomcat/tomcat-9/" | grep -oP 'v9\.\d+\.\d+' | sort -V | tail -1) && \
    curl -fsSL "https://dlcdn.apache.org/tomcat/tomcat-9/${TOMCAT_VERSION}/bin/apache-tomcat-${TOMCAT_VERSION#v}.tar.gz" -o /tmp/tomcat.tar.gz && \
    mkdir -p $CATALINA_HOME && \
    tar -xzf /tmp/tomcat.tar.gz -C $CATALINA_HOME --strip-components=1 && \
    rm /tmp/tomcat.tar.gz && \
    rm -rf $CATALINA_HOME/webapps/*

# Create appuser
RUN groupadd -r appuser && useradd -r -g appuser appuser

# Copy the WAR from builder stage
COPY --chown=appuser:appuser --from=builder /build/target/ROOT.war $CATALINA_HOME/webapps/ROOT.war

# Copy database seed file
COPY --chown=appuser:appuser src/.ebextensions/database-seed.json /tmp/database-seed.json

# Fix Tomcat directory ownership
RUN chown -R appuser:appuser $CATALINA_HOME

# Pass RDS connection info as JVM system properties via CATALINA_OPTS
# Set these at runtime via environment variables: RDS_HOSTNAME, RDS_PORT, RDS_DB_NAME, RDS_USERNAME, RDS_PASSWORD
ENV CATALINA_OPTS="-DRDS_HOSTNAME=${RDS_HOSTNAME} -DRDS_PORT=${RDS_PORT} -DRDS_DB_NAME=${RDS_DB_NAME} -DRDS_USERNAME=${RDS_USERNAME} -DRDS_PASSWORD=${RDS_PASSWORD}"

USER appuser

EXPOSE 8080

CMD ["catalina.sh", "run"]
