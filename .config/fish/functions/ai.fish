# AI session - adds a numbered opencode tab to the project's ai-<dir> workspace
function ai
    if not herdr status server >/dev/null 2>&1
        echo "herdr server not running — run `herdr` first"
        return 1
    end

    set -l base (basename $PWD)
    set -l slug (string sub -l 20 -- (string replace -r -a '[^a-z0-9_-]' '-' (string lower -- $base)))
    set -l ws_label "ai-$base"
    set -l ws_id (herdr workspace list | jq -r --arg l $ws_label '.result.workspaces[] | select(.label == $l) | .workspace_id' | head -n 1)
    set -l tab_id ""
    set -l pane_id ""

    if test -z "$ws_id"
        set -l created (herdr workspace create --cwd $PWD --label $ws_label --no-focus)
        set ws_id (echo $created | jq -r '.result.workspace.workspace_id')
        if test -z "$ws_id"
            echo "workspace create failed: $created"
            return 1
        end
        set tab_id (echo $created | jq -r '.result.tab.tab_id')
        set pane_id (echo $created | jq -r '.result.root_pane.pane_id')
        herdr tab rename $tab_id 00 >/dev/null
    else
        set -l labels (herdr tab list --workspace $ws_id | jq -r '.result.tabs[].label')
        set -l names (herdr agent list | jq -r --arg w $ws_id '.result.agents[]? | select(.workspace_id == $w and .name != null) | .name')
        set -l used $labels $names
        set -l counter 0
        while contains -- (printf "%02d" $counter) $used; or contains -- "ai-$slug-"(printf "%02d" $counter) $used
            set counter (math $counter + 1)
        end
        set -l tab_name (printf "%02d" $counter)
        set -l tab (herdr tab create --workspace $ws_id --cwd $PWD --label $tab_name --no-focus)
        set tab_id (echo $tab | jq -r '.result.tab.tab_id')
        set pane_id (echo $tab | jq -r '.result.root_pane.pane_id')
    end

    ~/.local/bin/herdr-ws-bottom $ws_id >/dev/null 2>&1

    set -l suffix (herdr tab get $tab_id | jq -r '.result.tab.label')
    set -l agent_name "ai-$slug-$suffix"
    if herdr agent list | jq -e --arg n $agent_name '.result.agents[]? | select(.name == $n)' >/dev/null 2>&1
        set agent_name "$agent_name-"(date +%s)
    end

    herdr agent start $agent_name --kind opencode --pane $pane_id >/dev/null
    or return 1
end
