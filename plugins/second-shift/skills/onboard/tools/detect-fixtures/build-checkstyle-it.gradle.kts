plugins {
    java
    checkstyle
}

val integrationTest by sourceSets.creating

tasks.register<Test>("integrationTest") {
    testClassesDirs = integrationTest.output.classesDirs
}
