(function () {
    const {projects, runs} = demo();
    const old = {id: 'old:x', org: 'old', name: 'missing'};
    const all = groups(projects, [old, projects[0]], '');
    if (all.length !== 2 || all[0].projects[0] !== old) throw Error('Saved projects');
    const matches = groups(projects, [], 'PLATFORM')[0].projects;
    if (matches.length !== 3) throw Error('Search');
    const chosen = selection([old, matches[0]], matches, true);
    if (chosen.length !== 4 || selection(chosen, matches, false)[0] !== old)
        throw Error('Scoped selection');
    const sorted = overview([old].concat(projects), runs, [], true);
    if (sorted[0].tag !== 'Failed' || sorted[3].tag !== 'Approval' || sorted[7].tag !== 'Empty')
        throw Error('Triage order');
    if (overview([old], [], [old.id], true)[0].tag !== 'Unavailable') throw Error('Missing project');
    return true;
})()
