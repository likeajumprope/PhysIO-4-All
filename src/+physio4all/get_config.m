function config = get_config(repoRoot, kind, id)
%GET_CONFIG Load a numbered stage recipe from its matching MATLAB file.
arguments
    repoRoot (1,1) string
    kind (1,1) string {mustBeMember(kind, ["preproc","model","glm","assess"])}
    id (1,1) string
end
id = lower(id);
if isempty(regexp(id, "^" + kind + "-[0-9]{3}$", 'once'))
    error("physio4all:InvalidConfigID", "Expected an ID like %s-001, got '%s'.", kind, id);
end
folder = fullfile(repoRoot, kind);
if kind == "model"
    folder = fullfile(repoRoot, "models");
end
name = "physio4all_" + replace(id, "-", "_");
if ~isfile(fullfile(folder, name + ".m"))
    error("physio4all:UnknownConfig", "Missing configuration file %s.m in %s.", name, folder);
end
oldPath = path;
cleanup = onCleanup(@() path(oldPath));
addpath(folder);
config = feval(name);
if string(config.id) ~= id
    error("physio4all:ConfigIDMismatch", "%s.m declares the ID '%s'.", name, config.id);
end
end
