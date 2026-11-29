allprojects {
    repositories {
        // Flutter's engine (io.flutter) is only on Flutter's own server.
        // Without this, Gradle asks Maven Central for it first, and when
        // Central rate-limits CI (HTTP 429) that miss fails the build.
        exclusiveContent {
            forRepository { maven("https://storage.googleapis.com/download.flutter.io") }
            filter { includeGroup("io.flutter") }
        }
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
