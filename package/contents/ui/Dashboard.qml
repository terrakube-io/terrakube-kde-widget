import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQ
import org.kde.plasma.components as PC
import org.kde.kirigami as K
import "Model.js" as M

Item {
    id: view
    required property var watch
    Layout.minimumWidth: 350
    Layout.minimumHeight: 330
    Layout.preferredWidth: 480
    Layout.preferredHeight: 705
    readonly property var w: watch
    readonly property bool multi: w.selected.some(p => p.org !== w.selected[0].org)
    readonly property bool home: !w.settings && !w.project && !w.current
    readonly property bool overview: home && !w.tab && !w.filter
    readonly property bool wide: width > 740 && overview
    readonly property var visibleRuns: w.runs.filter(r => w.project ? r.project === w.project.id : w.filter ? M.match(r, w.filter) : w.tab === 1 ? M.match(r, 'Attention') : !!r.id)
    function tone(s) {
        if (['Failed', 'Policy'].includes(s))
            return K.Theme.negativeTextColor;
        if (['Paused', 'Approval'].includes(s))
            return K.Theme.neutralTextColor;
        if (['Completed', 'No changes'].includes(s))
            return K.Theme.positiveTextColor;
        if (['Drift', 'Drifted'].includes(s))
            return K.Theme.backgroundColor.hslLightness < 0.5 ? '#d4adff' : '#773db3';
        return K.Theme.linkColor;
    }
    function back() {
        if (w.settings) {
            w.settings = false;
            w.navigate();
            w.refresh();
        } else if (w.current)
            w.current = null;
        else
            w.project = null;
    }
    component Txt: PC.Label {
        textFormat: Text.PlainText
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
    component Heading: Txt {
        font.bold: true
        opacity: 0.8
        Layout.topMargin: 6
    }
    component Action: PC.ToolButton {
        required property string hint
        Accessible.name: hint
        QQ.ToolTip.text: hint
        QQ.ToolTip.visible: hovered
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            Action {
                visible: !view.home && (!w.settings || w.connected || w.demo)
                hint: 'Back'
                icon.name: 'go-previous'
                enabled: !w.op
                onClicked: view.back()
            }
            Image {
                visible: view.home
                source: '../images/terrakube.svg'
                sourceSize.width: 32
                sourceSize.height: 32
            }
            ColumnLayout {
                spacing: 0
                Txt {
                    font.bold: true
                    font.pointSize: K.Theme.defaultFont.pointSize + 2
                    text: w.settings ? 'Settings' : w.current ? 'Run details' : w.project ? w.project.name : 'Terrakube Watch'
                }
                Txt {
                    opacity: 0.75
                    text: w.demo ? 'Offline demo · simple-aws-emulator' : w.project ? w.project.org : w.connected ? (view.multi || !w.selected.length ? w.selected.length + ' watchlist entries' : w.selected[0].org) : 'Connect to Terrakube'
                }
            }
            PC.BusyIndicator {
                visible: !!w.op
                running: visible
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
            }
            Action {
                visible: w.inPanel
                hint: 'Keep open'
                icon.name: 'window-pin'
                checkable: true
                checked: w.pinned
                onClicked: w.pinned = checked
            }
            Action {
                visible: !w.settings
                hint: 'Settings'
                icon.name: 'configure'
                enabled: !w.op
                onClicked: {
                    w.settings = true;
                    if (w.connected)
                        w.request('catalog');
                }
            }
        }
        Txt {
            visible: !!text
            text: w.notice
            color: K.Theme.neutralTextColor
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        RowLayout {
            visible: view.home
            Repeater {
                model: ['Projects', 'Attention', 'Activity']
                PC.Button {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    text: modelData
                    checked: w.tab === index
                    onClicked: {
                        w.tab = index;
                        w.filter = '';
                    }
                }
            }
        }
        RowLayout {
            visible: view.home
            Repeater {
                model: ['Failed', 'Approval', 'Running', 'Drift']
                PC.Button {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 90
                    checked: w.filter === modelData
                    contentItem: ColumnLayout {
                        spacing: 1
                        Txt {
                            font.bold: true
                            font.pointSize: K.Theme.defaultFont.pointSize + 4
                            color: view.tone(modelData)
                            text: w.runs.filter(r => M.match(r, modelData)).length
                        }
                        Txt {
                            text: modelData
                        }
                    }
                    onClicked: w.filter = w.filter === modelData ? '' : modelData
                }
            }
        }
        QQ.ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            QQ.ScrollBar.horizontal.policy: QQ.ScrollBar.AlwaysOff
            Connections {
                target: w
                function onCurrentChanged() {
                    scroll.contentItem.contentY = 0;
                }
                function onProjectChanged() {
                    scroll.contentItem.contentY = 0;
                }
                function onTabChanged() {
                    scroll.contentItem.contentY = 0;
                }
                function onFilterChanged() {
                    scroll.contentItem.contentY = 0;
                }
                function onSettingsChanged() {
                    scroll.contentItem.contentY = 0;
                }
            }
            ColumnLayout {
                width: scroll.availableWidth
                spacing: 5
                GridLayout {
                    visible: !w.settings && !w.current
                    Layout.fillWidth: true
                    columns: view.wide ? 2 : 1
                    columnSpacing: 20
                    ColumnLayout {
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        Layout.preferredWidth: 360
                        visible: view.overview
                        Heading {
                            text: 'Projects · ' + w.selected.length
                        }
                        Repeater {
                            model: view.overview ? w.selected : []
                            Entry {
                                required property var modelData
                                readonly property var list: w.runs.filter(r => r.project === modelData.id)
                                title: modelData.name
                                subtitle: [view.multi ? modelData.org : '', list.some(r => M.match(r, 'Drift')) ? 'Drift alert' : ''].filter(Boolean).join(' · ')
                                segments: list
                                tag: w.issues.includes(modelData.id) ? 'Unavailable' : (['Failed', 'Approval', 'Running', 'Completed'].find(s => list.some(r => M.match(r, s))) || (list.length ? 'Other' : 'Empty'))
                                onClicked: w.project = modelData
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        Layout.preferredWidth: 360
                        Heading {
                            text: w.project ? 'Workspaces' : w.filter ? w.filter + ' · select again to clear' : w.tab === 1 ? 'Needs attention' : w.tab === 2 ? 'Latest run per workspace' : 'Recent runs'
                        }
                        Txt {
                            visible: !view.visibleRuns.length
                            text: 'No matching runs'
                        }
                        Repeater {
                            model: view.overview ? view.visibleRuns.slice(0, view.wide ? 6 : 3) : view.visibleRuns
                            Entry {
                                required property var modelData
                                readonly property var r: modelData
                                title: r.ws
                                subtitle: [r.id ? '#' + r.id : '', w.selected.find(p => p.id === r.project)?.name, r.paused ? 'Checks paused' : r.drift === 'drifted' ? 'Drift detected' : ''].filter(Boolean).join(' · ')
                                tag: M.label(r, w.tab === 1 || w.filter === 'Drift')
                                onClicked: w.showRun(r)
                            }
                        }
                    }
                }
                ColumnLayout {
                    visible: !w.settings && !!w.current
                    readonly property var r: w.current || {}
                    Layout.fillWidth: true
                    Heading {
                        text: parent.r.ws || ''
                    }
                    Txt {
                        text: (parent.r.id ? 'Run #' + parent.r.id + ' · ' : '') + (parent.r.state || '')
                        color: view.tone(parent.r.state)
                    }
                    Txt {
                        text: parent.r.date ? new Date(parent.r.date).toLocaleString() : ''
                        visible: !!text
                    }
                    Heading {
                        text: 'Workspace drift'
                        visible: !!parent.r.drift || !!parent.r.paused
                    }
                    Txt {
                        text: parent.r.paused ? 'Paused · ' + (parent.r.failures || 0) + ' consecutive failures' : parent.r.drift || ''
                        visible: !!text
                        color: view.tone('Drift')
                    }
                    Txt {
                        visible: !!parent.r.driftPlan
                        text: M.counts(parent.r.driftPlan)
                    }
                    Heading {
                        text: 'Terraform plan'
                    }
                    Txt {
                        text: M.counts(parent.r.plan)
                    }
                    Heading {
                        text: 'Governance'
                    }
                    Txt {
                        text: 'Run policy · ' + (w.details.policy || 'No result')
                    }
                    Txt {
                        text: 'Workspace · ' + (parent.r.compliance || 'Unknown')
                    }
                    Heading {
                        text: 'Infracost'
                        visible: !!M.cost(w.details)
                    }
                    Txt {
                        text: M.cost(w.details)
                        visible: !!text
                    }
                    PC.Button {
                        visible: !!parent.r.id
                        enabled: !w.demo
                        text: 'Open run in Terrakube'
                        icon.name: 'open-link'
                        onClicked: Qt.openUrlExternally(w.cfg.web + '/organizations/' + w.current.project.split(':')[0] + '/workspaces/' + w.current.wid + '/runs/' + w.current.id)
                    }
                }
                ColumnLayout {
                    visible: w.settings
                    Layout.fillWidth: true
                    Heading {
                        text: 'Connection'
                    }
                    PC.TextField {
                        id: api
                        enabled: !w.connected && !w.op
                        visible: !w.demo
                        text: w.cfg.api
                        placeholderText: 'HTTPS API base'
                        Layout.fillWidth: true
                    }
                    PC.TextField {
                        id: web
                        enabled: !w.connected && !w.op
                        visible: !w.demo
                        text: w.cfg.web
                        placeholderText: 'HTTPS web UI base (optional)'
                        Layout.fillWidth: true
                    }
                    Txt {
                        visible: !w.demo
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: w.connected ? 'Expires ' + new Date(Number(w.cfg.expiry) * 1000).toLocaleString() : 'Choose a short lifetime in the browser. The Terraform CLI token may have full account access. Stored in KWallet.'
                    }
                    RowLayout {
                        PC.Button {
                            visible: !w.demo
                            text: w.connected ? 'Sign out' : w.op === 'login' ? 'Cancel' : 'Sign in ↗'
                            enabled: !w.op || w.op === 'login'
                            onClicked: {
                                if (w.op === 'login') {
                                    w.cancelLogin();
                                } else if (w.connected)
                                    w.request('logout');
                                else
                                    w.signIn(api.text, web.text);
                            }
                        }
                        PC.Button {
                            visible: !w.connected
                            enabled: !w.op
                            text: w.demo ? 'Leave demo' : 'Try offline demo'
                            onClicked: {
                                w.cfg.demo = !w.demo;
                                w.navigate();
                                w.notice = '';
                                w.runs = [];
                                w.updated = '';
                                w.settings = !w.demo;
                                w.refresh();
                            }
                        }
                    }
                    Heading {
                        text: 'Refresh interval'
                    }
                    PC.ComboBox {
                        Layout.fillWidth: true
                        readonly property var delays: [0, 15, 30, 60, 300, 900]
                        model: ['Manual only', '15 seconds', '30 seconds', '1 minute', '5 minutes', '15 minutes']
                        currentIndex: delays.indexOf(w.cfg.interval)
                        onActivated: i => w.cfg.interval = delays[i]
                    }
                    PC.CheckBox {
                        text: 'Refresh active jobs every 15 seconds'
                        checked: w.cfg.live
                        enabled: w.cfg.interval > 15
                        onClicked: w.cfg.live = checked
                    }
                    PC.CheckBox {
                        text: 'Notify on new failures and approvals'
                        checked: w.cfg.notify
                        onClicked: w.cfg.notify = checked
                    }
                    Heading {
                        visible: w.connected
                        text: 'Watchlist · ' + w.selected.length + ' selected'
                    }
                    PC.TextField {
                        id: query
                        visible: w.connected
                        placeholderText: 'Search organizations and projects'
                        Layout.fillWidth: true
                    }
                    Repeater {
                        model: w.connected ? w.catalog.concat(w.selected.filter(p => !w.catalog.some(x => x.id === p.id))) : []
                        PC.CheckBox {
                            required property var modelData
                            text: modelData.org + ' / ' + modelData.name
                            visible: text.toLowerCase().includes(query.text.toLowerCase())
                            checked: w.selected.some(p => p.id === modelData.id)
                            onClicked: w.toggle(modelData)
                        }
                    }
                }
            }
        }
        RowLayout {
            visible: !w.settings
            Txt {
                text: w.updated ? (w.demo ? w.updated : 'Updated ' + w.updated) : 'Choose projects in Settings'
                opacity: 0.75
            }
            PC.Button {
                text: 'Refresh'
                icon.name: 'view-refresh'
                enabled: !w.op
                onClicked: w.refresh()
            }
        }
    }
    component Entry: PC.ItemDelegate {
        required property string title
        required property string subtitle
        required property string tag
        property var segments: []
        Layout.fillWidth: true
        enabled: !w.op
        contentItem: RowLayout {
            ColumnLayout {
                spacing: 1
                Txt {
                    text: title
                    font.bold: true
                }
                Txt {
                    text: subtitle
                    visible: !!text
                    opacity: 0.75
                    font.pixelSize: 12
                }
            }
            Row {
                spacing: 2
                Repeater {
                    model: segments.slice(0, 8)
                    Rectangle {
                        required property var modelData
                        width: 8
                        height: 5
                        radius: 2
                        color: view.tone(modelData.state)
                    }
                }
            }
            PC.Label {
                text: tag
                textFormat: Text.PlainText
                color: view.tone(tag)
                font.bold: true
            }
            K.Icon {
                source: 'go-next'
                implicitWidth: 14
                implicitHeight: 14
            }
        }
    }
}
