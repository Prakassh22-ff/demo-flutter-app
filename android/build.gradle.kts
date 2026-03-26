

buildscript {
     val kotlin_version by extra("2.1.0") // Or your current kotlin version
    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        classpath("com.android.tools.build:gradle:8.4.1") // Or your current gradle version
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:$kotlin_version")
    }
}

// =================================================================
// THIS IS THE CRITICAL ADDITION
// =================================================================
allprojects {
    repositories {
        google()
        mavenCentral()
        maven("https://jitpack.io") // <-- ENSURE JITPACK IS HERE
    }
}
// =================================================================

rootProject.buildDir = file("../build")
subprojects {
    project.buildDir = File(rootProject.buildDir, project.name)
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register("clean", Delete::class) {
    delete(rootProject.buildDir)
}