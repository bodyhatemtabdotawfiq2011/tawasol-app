here#!/usr/bin/env bash
set -e

MANIFEST="android/app/src/main/AndroidManifest.xml"
if [ -f "$MANIFEST" ]; then
  for perm in INTERNET RECORD_AUDIO MODIFY_AUDIO_SETTINGS POST_NOTIFICATIONS; do
    tag="<uses-permission android:name=\"android.permission.${perm}\" />"
    grep -q "$perm" "$MANIFEST" || sed -i "s|<application|${tag}\n    <application|" "$MANIFEST"
  done
fi

MAIN_JAVA=$(find android/app/src/main -name "MainActivity.java" | head -n 1 || true)
if [ -n "$MAIN_JAVA" ]; then
  python3 - "$MAIN_JAVA" <<'EOF'
from pathlib import Path
import sys

p = Path(sys.argv[1])
txt = p.read_text(encoding="utf-8")

if "requestPermissions(" not in txt and "super.onCreate(savedInstanceState);" in txt:
    req = (
        "\n        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {\n"
        "            requestPermissions(new String[]{android.Manifest.permission.POST_NOTIFICATIONS, android.Manifest.permission.RECORD_AUDIO}, 1001);\n"
        "        } else if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.M) {\n"
        "            requestPermissions(new String[]{android.Manifest.permission.RECORD_AUDIO}, 1001);\n"
        "        }\n"
    )
    txt = txt.replace("super.onCreate(savedInstanceState);", "super.onCreate(savedInstanceState);" + req, 1)

if "onPermissionRequest" not in txt and "}" in txt:
    hook = (
        "\n    @Override\n"
        "    public void onStart() {\n"
        "        super.onStart();\n"
        "        if (getBridge() != null && getBridge().getWebView() != null) {\n"
        "            getBridge().getWebView().setWebChromeClient(new com.getcapacitor.BridgeWebChromeClient(getBridge()) {\n"
        "                @Override\n"
        "                public void onPermissionRequest(final android.webkit.PermissionRequest request) {\n"
        "                    runOnUiThread(() -> request.grant(request.getResources()));\n"
        "                }\n"
        "            });\n"
        "        }\n"
        "    }\n}\n"
    )
    idx = txt.rfind("}")
    txt = txt[:idx] + hook

p.write_text(txt, encoding="utf-8")
EOF
fi
