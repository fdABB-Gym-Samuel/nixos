import QtQuick
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import CatppuccinBar
import AnkiBar

// anki-bar's idle view (settings.idleQml): "All done for <time until due>", the time
// in the wallpaper's accent, over a random study-break image. Click the image for another.
Item {
    id: root
    property var settings: null
    property real textScale: 1.0

    FolderListModel {
        id: images
        folder: "file://@memes@"
        showDirs: false
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.gif", "*.webp", "*.PNG", "*.JPG", "*.JPEG", "*.GIF", "*.WEBP"]
        onCountChanged: if (root.current === "") root.next()
    }

    property string current: ""
    // A random image, never the one already shown (when there are two or more).
    function next() {
        const n = images.count;
        if (n === 0) { current = ""; return; }
        let i = Math.floor(Math.random() * n);
        if (n > 1 && images.get(i, "fileUrl").toString() === current)
            i = (i + 1 + Math.floor(Math.random() * (n - 1))) % n;
        current = images.get(i, "fileUrl").toString();
        console.info("anki idle: image " + images.get(i, "fileName"));
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Math.round(8 * root.textScale)

        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.StyledText
            // Before the first sync (or offline) there is no due time: show the plugin's own line.
            text: Anki.nextDueText
                ? "All done for <font color=\"" + Theme.mauve + "\"><b>" + Anki.nextDueText + "</b></font>"
                : Anki.hint
            color: Theme.text
            font.family: Theme.font
            font.pixelSize: Math.round(20 * root.textScale)
            elide: Text.ElideRight
        }

        AnimatedImage {
            id: pic
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.current !== ""
            source: root.current
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.next()
            }
        }
        Item { Layout.fillHeight: true; visible: !pic.visible }
    }

    property string due: Anki.nextDueText
    onDueChanged: if (due) console.info("anki idle: all done for " + due)
}
