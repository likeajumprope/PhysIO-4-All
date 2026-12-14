function outputs = run_stage(folder, settings, inputs, force, execute)
%RUN_STAGE Resume a named stage only when its recipe and inputs agree.
%   A missing manifest also covers an interrupted first build. The stage
%   clears its incomplete work before retrying. Publish provenance last.
file = fullfile(folder, "provenance.json");
current.settings = settings;
current.inputs = inputs;
encoded = jsonencode(current, PrettyPrint=true);
rebuild = force || ~isfile(file);
if ~rebuild
    saved = jsondecode(fileread(file));
    wanted = jsondecode(encoded);  % Compare the same JSON representation.
    if ~isequaln(saved.settings, wanted.settings)
        fields = union(fieldnames(saved.settings), fieldnames(wanted.settings));
        changed = false(size(fields));
        for i = 1:numel(fields)
            f = fields{i};
            changed(i) = ~isfield(saved.settings,f) || ~isfield(wanted.settings,f) || ...
                ~isequaln(saved.settings.(f), wanted.settings.(f));
        end
        error("physio4all:StageConfigMismatch", ...
            "Settings changed in %s (%s). Select a new ID or explicitly use OverwriteFrom.", ...
            folder, strjoin(fields(changed), ", "));
    end
    rebuild = ~isequaln(saved.inputs, wanted.inputs);
end
if rebuild && isfile(file)
    delete(file); % An interrupted replacement must not look complete.
end
outputs = execute(rebuild);
if rebuild
    pending = string(tempname(folder)) + ".json";
    writelines(string(encoded), pending);
    movefile(pending, file, 'f');
end
end
