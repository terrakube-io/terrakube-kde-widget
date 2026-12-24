import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQ
import org.kde.kirigami as K
import "Model.js" as M

Rectangle {
    id: view
    color: K.Theme.backgroundColor
    readonly property color ink: K.Theme.textColor
    readonly property bool dark: color.hslLightness < 0.5
    readonly property color accent: dark ? '#cba8ff' : '#66399c'
    readonly property bool choosing: w.settings && w.connected && !w.preferences
    readonly property bool empty: home && !w.selected.length
    readonly property var groups: choosing ? M.groups(w.catalog, w.selected, query.text) : []
    readonly property var sorted: M.overview(w.selected, w.runs, w.issues, !!w.updated)
    property var expandedOrgs: []
    property double now: Date.now()
    Timer {
        interval: 60000
        running: view.visible
        triggeredOnStart: true
        repeat: true
        onTriggered: view.now = Date.now()
    }
    property int page: 0
    readonly property int size: wide ? 8 : 5
    readonly property int pages: Math.max(1, Math.ceil(sorted.length / size))
    onPagesChanged: page = Math.min(page, pages - 1)
    onChoosingChanged: {
        if (query) query.clear();
        if (scroll) scroll.contentItem.contentY = 0;
    }
    function choose() {
        w.preferences = false;
        w.settings = true;
        if (w.connected)
            w.request('catalog');
    }
    required property var watch
    Layout.minimumWidth: 350
    Layout.minimumHeight: 330
    Layout.preferredWidth: 480
    Layout.preferredHeight: 705
    readonly property var w: watch
    readonly property bool multi: w.selected.some(p => p.org !== w.selected[0].org)
    readonly property bool home: !w.settings && !w.project && !w.current
    readonly property bool overview: home && !empty && !w.tab && !w.filter
    readonly property bool wide: width > 740 && overview
    readonly property var visibleRuns: w.runs.filter(r => w.project ? r.project === w.project.id : w.filter ? M.match(r, w.filter) : w.tab === 1 ? M.match(r, 'Attention') : !!r.id)
    function tone(s) {
        if (['Failed', 'Policy'].includes(s))
            return dark ? '#ff939e' : '#ac253b';
        if (['Paused', 'Approval'].includes(s))
            return dark ? '#ffcc76' : '#854800';
        if (['Completed', 'No changes'].includes(s))
            return dark ? '#77e1b0' : '#126546';
        if (['Drift', 'Drifted'].includes(s))
            return K.Theme.backgroundColor.hslLightness < 0.5 ? '#d4adff' : '#773db3';
        if (['Running', 'Queued'].includes(s))
            return dark ? '#91caff' : '#145d94';
        return view.ink;
    }
    function back() {
        if (w.settings) {
            page = 0;
            w.tab = 0;
            w.settings = false;
            w.navigate();
            w.refresh();
        } else if (w.current)
            w.current = null;
        else
            w.project = null;
    }
    component Field: QQ.TextField {
        color: view.ink
        placeholderTextColor: Qt.alpha(view.ink, 0.72)
        background: Rectangle {
            radius: 6
            color: Qt.alpha(view.ink, 0.045)
            border.color: parent.activeFocus ? view.accent : Qt.alpha(view.ink, 0.35)
        }
    }
    component Txt: QQ.Label {
        color: view.ink
        textFormat: Text.PlainText
        elide: Text.ElideRight
        Layout.fillWidth: true
    }
    component Heading: Txt {
        font.bold: true
        opacity: 0.8
        Layout.topMargin: 6
    }
    component Card: Rectangle {
        default property alias items: body.data
        Layout.fillWidth: true
        implicitHeight: body.implicitHeight + 22
        radius: 8
        color: Qt.alpha(view.ink, 0.045)
        ColumnLayout {
            id: body
            x: 12
            y: 11
            width: parent.width - 24
            spacing: 6
        }
    }
    component Changes: RowLayout {
        id: changes
        required property var counts
        visible: !!counts
        Layout.fillWidth: true
        Repeater {
            model: ['Create', 'Update', 'Destroy']
            Rectangle {
                required property int index
                required property string modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 95
                implicitHeight: value.implicitHeight + 14
                radius: 6
                color: Qt.alpha(value.color, 0.09)
                QQ.Label {
                    id: value
                    anchors.centerIn: parent
                    font.bold: true
                    color: view.tone(['Completed', 'Running', 'Failed'][index])
                    text: modelData + '  ' + (changes.counts ? changes.counts[index] : 0)
                }
            }
        }
    }
    component Selector: QQ.Button {
        id: selector
        horizontalPadding: 5
        verticalPadding: 6
        background: Rectangle {
            radius: 5
            color: Qt.alpha(view.accent, selector.checked ? 0.2 : selector.hovered ? 0.12 : 0.04)
            border.color: selector.checked || selector.visualFocus ? view.accent : Qt.alpha(view.ink, 0.18)
        }
    }
    component Action: QQ.ToolButton {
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
                    text: view.choosing ? 'Watchlist' : w.settings ? 'Settings' : w.current ? 'Run details' : w.project ? w.project.name : 'Terrakube Watch'
                }
                Txt {
                    opacity: 0.75
                    text: view.choosing ? 'Choose projects to monitor' : w.demo ? 'Offline demo · simple-aws-emulator' : w.project ? w.project.org : w.connected ? (view.multi || !w.selected.length ? w.selected.length + ' selected projects' : w.selected[0].org) : 'Connect to Terrakube'
                }
            }
            QQ.BusyIndicator {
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
                onClicked: view.choose()
            }
        }
        Txt {
            visible: !!text
            text: w.notice
            color: view.ink
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        RowLayout {
            visible: view.home && !view.empty
            Repeater {
                model: ['Projects', 'Attention', 'Activity']
                Selector {
                    required property string modelData
                    required property int index
                    Layout.fillWidth: true
                    text: modelData
                    contentItem: QQ.Label {
                        color: view.ink
                        font.bold: parent.checked
                        text: parent.text
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    checked: w.tab === index
                    onClicked: {
                        w.tab = index;
                        w.filter = '';
                    }
                }
            }
        }
        RowLayout {
            visible: view.home && !view.empty
            Repeater {
                model: ['Failed', 'Approval', 'Running', 'Drift']
                Selector {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 90
                    Accessible.name: modelData + ' ' + w.runs.filter(r => M.match(r, modelData)).length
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
        RowLayout {
            visible: w.settings && w.connected
            Repeater {
                model: ['Watchlist', 'Preferences']
                Selector {
                    required property int index
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 150
                    text: modelData
                    checked: index === Number(w.preferences)
                    contentItem: QQ.Label {
                        color: view.ink
                        text: parent.text
                        horizontalAlignment: Text.AlignHCenter
                        font.bold: parent.checked
                    }
                    onClicked: w.preferences = index === 1
                }
            }
        }
        RowLayout {
            visible: view.choosing
            Field {
                id: query
                Layout.fillWidth: true
                placeholderText: 'Find organization or project'
                onTextChanged: scroll.contentItem.contentY = 0
            }
            Action {
                visible: !!query.text
                icon.name: 'edit-clear'
                hint: 'Clear search'
                onClicked: query.clear()
            }
            Action {
                hint: 'Reload projects'
                enabled: !w.op
                icon.name: 'view-refresh'
                onClicked: w.request('catalog')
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
                    visible: !w.settings && !w.current && !view.empty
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
                            model: view.overview ? view.sorted.slice(view.page * view.size, (view.page + 1) * view.size) : []
                            Entry {
                                required property var modelData
                                readonly property var p: modelData.project
                                title: p.name
                                subtitle: [view.multi ? p.org : '', modelData.tag === 'Unavailable' || modelData.tag === 'Pending' ? '' : modelData.list.length + (modelData.list.length === 1 ? ' workspace' : ' workspaces'),
                                    modelData.tag !== 'Drift' && modelData.list.some(r => M.match(r, 'Drift')) ? 'Drift alert' : ''].filter(Boolean).join(' · ')
                                states: modelData.list
                                tag: modelData.tag
                                onClicked: w.project = p
                            }
                        }
                        RowLayout {
                            visible: view.pages > 1
                            Action {
                                icon.name: 'go-previous'
                                hint: 'Previous projects'
                                enabled: view.page > 0
                                onClicked: view.page--
                            }
                            Txt {
                                horizontalAlignment: Text.AlignHCenter
                                text: 'Page ' + (view.page + 1) + ' of ' + view.pages
                            }
                            Action {
                                icon.name: 'go-next'
                                hint: 'Next projects'
                                enabled: view.page + 1 < view.pages
                                onClicked: view.page++
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        Layout.preferredWidth: 360
                        Heading {
                            text: w.project ? 'Workspaces · ' + view.visibleRuns.length + '     Needs attention · ' + view.visibleRuns.filter(r => M.match(r, 'Attention')).length : w.filter ? w.filter + ' · select again to clear' : w.tab === 1 ? 'Needs attention' : w.tab === 2 ? 'Latest run per workspace' : 'Recent runs'
                        }
                        Txt {
                            visible: !view.visibleRuns.length
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            text: w.op === 'snapshot' ? 'Loading workspaces…' : w.project ? (w.issues.includes(w.project.id) ? 'Project unavailable' : 'No workspaces') : w.tab === 1 && !w.filter && w.updated && !w.issues.length ? 'Nothing needs attention' : 'No matching runs'
                        }
                        Repeater {
                            model: view.overview ? view.visibleRuns.slice(0, view.wide ? 6 : 3) : view.visibleRuns
                            Entry {
                                required property var modelData
                                readonly property var r: modelData
                                title: r.ws
                                subtitle: [r.id ? '#' + r.id : '', r.paused ? 'Checks paused' : r.drift === 'drifted' ? 'Drift detected' : '', M.age(r.date, view.now), w.project ? '' : w.selected.find(p => p.id === r.project)?.name].filter(Boolean).join(' · ')
                                tag: M.label(r, w.tab === 1 || w.filter === 'Drift')
                                onClicked: w.showRun(r)
                            }
                        }
                    }
                }
                ColumnLayout {
                    visible: !w.settings && !!w.current
                    id: run
                    readonly property var r: w.current || {}
                    readonly property bool samePlan: !!r.driftPlan && !!r.plan && String(r.driftJob) === String(r.id) && r.driftPlan.join() === r.plan.join()
                    Layout.fillWidth: true
                    spacing: 9
                    Txt {
                        font.bold: true
                        font.pointSize: K.Theme.defaultFont.pointSize + 2
                        text: run.r.ws || ''
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                    RowLayout {
                        Txt {
                            text: (run.r.id ? 'Run #' + run.r.id + ' · ' : '') + (run.r.state || '')
                            color: view.tone(run.r.state)
                            font.bold: true
                        }
                        QQ.Label {
                            color: view.ink
                            text: M.age(run.r.date, view.now)
                        }
                    }
                    Txt {
                        text: run.r.date ? Qt.formatDateTime(new Date(run.r.date), 'dd MMM yyyy · hh:mm:ss t') : ''
                        visible: !!text
                        opacity: 0.8
                    }
                    Card {
                        visible: !!run.r.drift || !!run.r.paused
                        Txt {
                            font.bold: true
                            text: 'Workspace drift' + (run.r.driftJob ? ' · Run #' + run.r.driftJob : '')
                        }
                        Txt {
                            text: run.r.paused ? 'Checks paused' + (run.r.failures ? ' · ' + run.r.failures + ' consecutive failures' : '') :
                                  run.r.drift === 'drifted' ? 'Drift detected' : run.r.drift === 'clean' ? 'No drift detected' :
                                  run.r.drift === 'never_checked' ? 'Never checked' : run.r.drift || ''
                            color: view.tone(run.r.paused ? 'Paused' : run.r.drift === 'clean' ? 'Completed' : 'Drift')
                        }
                        Changes { counts: run.samePlan ? null : run.r.driftPlan }
                    }
                    Card {
                        visible: !!run.r.id
                        Txt {
                            font.bold: true
                            text: run.samePlan ? 'Terraform plan · Drift changes' : 'Terraform plan'
                        }
                        Changes { counts: run.r.plan }
                        Txt {
                            visible: !run.r.plan
                            text: 'Plan unavailable'
                        }
                    }
                    Card {
                        Txt { text: 'Governance'; font.bold: true }
                        Txt {
                            text: 'Workspace · ' + (run.r.compliance || 'Unknown')
                            color: view.tone(run.r.compliance === 'NON_COMPLIANT' ? 'Failed' : run.r.compliance === 'COMPLIANT' ? 'Completed' : '')
                        }
                        Txt {
                            visible: !!run.r.id
                            text: 'Run policy · ' + (w.op === 'context' ? 'Loading…' : w.details.policy || (w.details.error ? 'Unavailable' : w.details.pending ? 'Pending' : 'No result'))
                            color: view.tone(['FAILED', 'FAIL'].includes(String(w.details.policy).toUpperCase()) ? 'Failed' : '')
                        }
                        Txt {
                            visible: !!text
                            text: M.contextMessage(w.details)
                            color: view.tone('Paused')
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                    Card {
                        visible: !!M.cost(w.details)
                        Txt { text: 'Infracost'; font.bold: true }
                        Txt {
                            text: M.cost(w.details)
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                        }
                    }
                    QQ.Button {
                        visible: !!run.r.id
                        Layout.fillWidth: true
                        enabled: !w.demo
                        text: 'Open run in Terrakube'
                        icon.name: 'open-link'
                        onClicked: Qt.openUrlExternally(w.cfg.web + '/organizations/' + w.current.project.split(':')[0] + '/workspaces/' + w.current.wid + '/runs/' + w.current.id)
                    }
                }
                ColumnLayout {
                    visible: view.empty
                    Layout.fillWidth: true
                    Heading { text: 'Choose your first project' }
                    Txt {
                        text: 'Select projects to see runs, approvals and drift alerts here.'
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                    QQ.Button {
                        text: 'Select projects'
                        onClicked: view.choose()
                    }
                }
                ColumnLayout {
                    visible: view.choosing
                    Layout.fillWidth: true
                    Txt {
                        visible: !view.groups.length
                        text: w.op === 'catalog' ? 'Loading projects…' : query.text ? 'No matching projects' : 'No projects available'
                    }
                    Repeater {
                        model: view.groups
                        ColumnLayout {
                            id: group
                            required property var modelData
                            readonly property bool expanded: view.expandedOrgs.includes(modelData.id)
                            readonly property var projects: modelData.projects
                            readonly property int count: projects.filter(p => w.selected.some(x => x.id === p.id)).length
                            Layout.fillWidth: true
                            spacing: 1
                            RowLayout {
                                QQ.ItemDelegate {
                                    Layout.fillWidth: true
                                    background: Rectangle {
                                        radius: 6
                                        color: Qt.alpha(view.ink, parent.hovered ? 0.1 : 0.045)
                                    }
                                    enabled: !query.text
                                    Accessible.name: group.modelData.org
                                    onClicked: {
                                        const id = group.modelData.id;
                                        view.expandedOrgs = group.expanded ? view.expandedOrgs.filter(x => x !== id) : view.expandedOrgs.concat(id);
                                    }
                                    contentItem: RowLayout {
                                        K.Icon {
                                            visible: !query.text
                                            source: group.expanded ? 'arrow-down' : 'arrow-right'
                                            implicitWidth: 14
                                            implicitHeight: 14
                                        }
                                        Txt {
                                            font.bold: true
                                            text: group.modelData.org
                                        }
                                        QQ.Label {
                                            color: view.accent
                                            text: group.count + ' / ' + group.projects.length
                                        }
                                    }
                                }
                                Selector {
                                    contentItem: QQ.Label {
                                        color: view.accent
                                        text: parent.text
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                    text: group.count === group.projects.length ? (query.text ? 'Clear matches' : 'Clear') : query.text ? 'Select matches' : 'Select all'
                                    onClicked: w.setSelection(group.projects, group.count !== group.projects.length)
                                }
                            }
                            Repeater {
                                model: group.expanded || query.text ? group.projects : []
                                QQ.CheckBox {
                                    required property var modelData
                                    Layout.leftMargin: 22
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    checked: w.selected.some(p => p.id === modelData.id)
                                    onClicked: w.setSelection([modelData], checked)
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 1
                                color: Qt.alpha(view.ink, 0.13)
                            }
                        }
                    }
                }
                ColumnLayout {
                    visible: w.settings && !view.choosing
                    Layout.fillWidth: true
                    Heading {
                        visible: !w.connected && !w.demo
                        text: 'Connection'
                    }
                    Card {
                        visible: w.connected
                        Txt { font.bold: true; text: w.temporaryId ? 'Temporary session' : 'Saved in KWallet' }
                        Txt { text: w.connected ? 'Expires ' + Qt.formatDateTime(new Date(Number(w.expiry) * 1000), 'dd MMM yyyy · hh:mm t') : '' }
                        Txt { text: 'API  ·  ' + w.cfg.api; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone }
                        Txt { text: 'Web  ·  ' + w.cfg.web; wrapMode: Text.WrapAnywhere; elide: Text.ElideNone }
                    }
                    Field {
                        id: api
                        enabled: !w.op
                        visible: !w.demo && !w.connected
                        text: w.cfg.api
                        placeholderText: 'HTTPS API base'
                        Layout.fillWidth: true
                    }
                    Field {
                        id: web
                        enabled: !w.op
                        visible: !w.demo && !w.connected
                        text: w.cfg.web
                        placeholderText: 'HTTPS web UI base (optional)'
                        Layout.fillWidth: true
                    }
                    Txt {
                        visible: !w.demo && !w.connected
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: 'Choose a short lifetime in the browser. The Terraform CLI token may have full account access.'
                    }
                    QQ.CheckBox {
                        visible: !w.demo && !w.connected
                        checked: w.useWallet
                        enabled: !w.op
                        text: 'Remember sign-in in KWallet'
                        onClicked: w.useWallet = checked
                    }
                    Txt {
                        visible: !w.demo && !w.connected && !w.useWallet
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: 'Temporary sign-in ends when the widget unloads or the token expires.'
                    }
                    RowLayout {
                        QQ.Button {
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
                        QQ.Button {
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
                    QQ.ComboBox {
                        implicitWidth: 180
                        Accessible.name: 'Refresh interval'
                        indicator: K.Icon {
                            source: 'arrow-down'
                            implicitWidth: 16
                            implicitHeight: 16
                            x: parent.width - width - 10
                            y: (parent.height - height) / 2
                        }
                        contentItem: QQ.Label {
                            text: parent.displayText
                            color: view.ink
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            radius: 6
                            color: Qt.alpha(view.ink, 0.06)
                            border.color: parent.activeFocus ? view.accent : Qt.alpha(view.ink, 0.35)
                        }
                        Layout.fillWidth: true
                        readonly property var delays: [0, 15, 30, 60, 300, 900]
                        model: ['Manual only', '15 seconds', '30 seconds', '1 minute', '5 minutes', '15 minutes']
                        currentIndex: delays.indexOf(w.cfg.interval)
                        onActivated: i => w.cfg.interval = delays[i]
                    }
                    QQ.CheckBox {
                        text: 'Refresh active jobs every 15 seconds'
                        checked: w.cfg.live
                        enabled: w.cfg.interval > 15
                        onClicked: w.cfg.live = checked
                    }
                    QQ.CheckBox {
                        text: 'Notify on new failures and approvals'
                        checked: w.cfg.notify
                        onClicked: w.cfg.notify = checked
                    }
                }
            }
        }
        RowLayout {
            visible: w.settings && w.connected
            Txt { text: w.selected.length + ' selected' }
            QQ.Button {
                text: 'View dashboard'
                enabled: !w.op
                onClicked: view.back()
            }
        }
        RowLayout {
            visible: !w.settings && !view.empty
            Txt {
                text: w.updated ? (w.demo ? w.updated : 'Updated ' + w.updated) : w.op ? 'Loading…' : 'No update yet'
                opacity: 0.75
            }
            QQ.Button {
                text: 'Refresh'
                icon.name: 'view-refresh'
                enabled: !w.op
                onClicked: w.refresh()
            }
        }
    }
    component Entry: QQ.ItemDelegate {
        required property string title
        required property string subtitle
        required property string tag
        property var states: []
        id: entry
        Accessible.name: title + ' ' + subtitle + ' ' + tag
        background: Rectangle {
            radius: 7
            color: Qt.alpha(view.ink, entry.hovered ? 0.11 : 0.045)
            border.color: entry.visualFocus ? view.accent : 'transparent'
        }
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
                visible: entry.states.length > 1 && entry.width > 390
                Repeater {
                    model: ['Failed', 'Approval', 'Running', 'Completed', 'Other']
                    Rectangle {
                        required property string modelData
                        readonly property int count: entry.states.filter(r => modelData === 'Other'
                            ? !['Failed', 'Approval', 'Running', 'Queued', 'Completed'].includes(r.state)
                            : M.match(r, modelData)).length
                        width: 52 * count / Math.max(1, entry.states.length)
                        height: 6
                        color: view.tone(modelData)
                        opacity: modelData === 'Other' ? 0.3 : 0.9
                    }
                }
            }
            Rectangle {
                implicitWidth: badge.implicitWidth + 16
                implicitHeight: badge.implicitHeight + 8
                color: Qt.alpha(badge.color, 0.09)
                radius: 6
                QQ.Label {
                    id: badge
                    anchors.centerIn: parent
                    readonly property string symbol: ({Failed: '×', Completed: '✓', Running: '↻', Approval: '◷', Paused: 'Ⅱ', Policy: '!', Drifted: '↕', Drift: '↕'})[entry.tag] || ''
                    text: (symbol ? symbol + '  ' : '') + entry.tag
                    textFormat: Text.PlainText
                    color: view.tone(entry.tag)
                    font.bold: true
                }
            }
            K.Icon {
                source: 'go-next'
                implicitWidth: 14
                implicitHeight: 14
            }
        }
    }
}
