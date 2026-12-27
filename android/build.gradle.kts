allprojects {
    repositories {
        google()
        maven { url = uri("https://storage.googleapis.com/download.flutter.io") }
        maven { url = uri("https://maven-central.storage-download.googleapis.com/maven2/") }
    }
}

subprojects {
    repositories.whenObjectAdded {
        if (this is MavenArtifactRepository) {
            val u = url.toString()
            if (u.startsWith("https://repo.maven.apache.org/maven2") || u.startsWith("https://repo1.maven.org/maven2")) {
                setUrl("https://maven-central.storage-download.googleapis.com/maven2/")
            }
        }
    }
    afterEvaluate {
        repositories.all {
            if (this is MavenArtifactRepository) {
                val u = url.toString()
                if (u.startsWith("https://repo.maven.apache.org/maven2") || u.startsWith("https://repo1.maven.org/maven2")) {
                    setUrl("https://maven-central.storage-download.googleapis.com/maven2/")
                }
            }
        }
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
