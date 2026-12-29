val useAliyunMirror =
    providers.gradleProperty("useAliyunMirror").orNull.equals("true", ignoreCase = true) ||
        providers.environmentVariable("PICLOUD_USE_ALIYUN_MIRROR").orNull.equals("true", ignoreCase = true)

allprojects {
    repositories {
        if (useAliyunMirror) {
            maven { url = uri("https://maven.aliyun.com/repository/google") }
            maven { url = uri("https://maven.aliyun.com/repository/public") }
        }
        google()
        mavenCentral()
    }
}

subprojects {
    buildscript {
        repositories {
            if (useAliyunMirror) {
                maven { url = uri("https://maven.aliyun.com/repository/google") }
                maven { url = uri("https://maven.aliyun.com/repository/public") }
            }
            google()
            mavenCentral()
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

    // Disable Kotlin incremental caches only when a plugin subproject resides on a different
    // Windows drive root than the redirected build directory (avoids cross-root cache close errors).
    if (project.projectDir.toPath().root != newSubprojectBuildDir.asFile.toPath().root) {
        project.extensions.extraProperties.set("kotlin.incremental", "false")
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
