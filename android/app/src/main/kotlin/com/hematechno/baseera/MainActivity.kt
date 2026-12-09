package com.hematechno.baseera

import com.ryanheise.audioservice.AudioServiceActivity

/// AudioServiceActivity keeps the recitation service alive across configuration changes and
/// lets the media notification reopen the app.
class MainActivity : AudioServiceActivity()
