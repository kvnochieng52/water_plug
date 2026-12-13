allprojects {
    repositories {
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
    tasks.matching {
        it.name.startsWith("configureCMake") || it.name.startsWith("generateJsonModel")
    }.configureEach {
        doNotTrackState(
            "Workaround: Gradle 9.5 + AGP 9.3.1 declare CMake metadata-timing files " +
                "as outputs but don't always create them, breaking incremental hashing.",
        )
    }

    // Force a modern compileSdk on every Flutter plugin subproject. Plugins
    // like geocoding_android still declare compileSdk=33, which now trips a
    // newer AndroidX requirement (annotation-experimental:1.4.0 wants >=34).
    afterEvaluate {
        val libExt = extensions.findByType(com.android.build.gradle.LibraryExtension::class.java)
        if (libExt != null) {
            libExt.compileSdk = 36
        }
    }

    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
