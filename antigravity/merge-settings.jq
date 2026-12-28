def expand_home:
    if startswith("read_file(~/") then "read_file(" + $home + "/" + .[12:]
    elif startswith("write_file(~/") then "write_file(" + $home + "/" + .[13:]
    else . end;
.[0] as $l | .[1] as $t | ($l * $t)
| reduce ("allow", "ask", "deny") as $k (.;
    if $t.permissions[$k] then
        .permissions[$k] = (($l.permissions[$k] // []) + $t.permissions[$k] | map(expand_home) | unique)
    else . end)
| if .permissions.ask then
    .permissions.ask -= ["command(git push)"]
    | if .permissions.ask == [] then del(.permissions.ask) else . end
else . end
| if .permissions.deny then
    .permissions.deny -= [
        "command(regex:\\bgit\\b.*\\bpush\\b.*(\\s|:)(refs/heads/)?(main|master)(\\s|$))",
        "command(regex:\\bgit\\b.*\\bpush\\b.*\\s(-f|-d|--force\\S*|--del\\S*|--mir\\S*|--pru\\S*)(\\s|$))",
        "command(regex:\\bgit\\b.*\\bpush\\b.*\\s[+:]\\S+)"
    ]
else . end
