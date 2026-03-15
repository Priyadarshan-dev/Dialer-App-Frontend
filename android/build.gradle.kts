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

    afterEvaluate {
        if (project.hasProperty("android")) {
            val android = project.extensions.getByName("android") as com.android.build.gradle.BaseExtension
            // Fix for the package attribute in manifest which is forbidden in AGP 8.x
            val manifestFile = project.file("src/main/AndroidManifest.xml")
            if (manifestFile.exists()) {
                val content = manifestFile.readText()
                val packageMatch = Regex("package=\"([^\"]*)\"").find(content)
                if (packageMatch != null) {
                    val packageName = packageMatch.groupValues[1]
                    if (android.namespace == null) {
                        android.namespace = packageName
                    }
                    val newContent = content.replace(Regex("package=\"[^\"]*\""), "")
                    manifestFile.writeText(newContent)
                }
            }
            
            // Fallback if no manifest package was found
            if (android.namespace == null) {
                if (project.name.contains("twilio_voice")) {
                    android.namespace = "com.twilio.twilio_voice"
                } else {
                    android.namespace = "com.dialer.dependency.${project.name.replace("-", ".").replace("_", ".")}"
                }
            }
        }
    }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
