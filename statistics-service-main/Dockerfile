FROM eclipse-temurin:17-jdk

ARG JAR_FILE=target/statistics-service-0.0.1-SNAPSHOT.jar

ENV SPRING_DATASOURCE_USERNAME=robb
ENV SPRING_DATASOURCE_PASSWORD=R0bb-Pg-2023!

ADD ${JAR_FILE} app.jar

ENTRYPOINT ["java", "-jar", "/app.jar"]
