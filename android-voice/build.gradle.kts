plugins {
    id("com.android.library") version "8.7.3"
    id("org.jetbrains.kotlin.android") version "2.0.21"
}
android {
    namespace = "com.vozrozhdenie.voice"
    compileSdk = 35
    sourceSets.getByName("main").res.srcDir("generated/firebase/res")
    defaultConfig { minSdk = 24 }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}
dependencies {
    compileOnly("org.godotengine:godot:4.4.1.stable")
    implementation("com.google.firebase:firebase-messaging:25.0.1")
}
