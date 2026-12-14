function signature = input_signature(filename, root)
%INPUT_SIGNATURE Identify an input by path, size, and modification time.
arguments
    filename {mustBeTextScalar}
    root (1,1) string = ""
end
signature.path = string(filename);
if strlength(signature.path) == 0
    return
end
if root ~= ""
    % Use dataset-relative paths so moving a dataset preserves its identity.
    prefix = strip(replace(root, "\", "/"), "right", "/") + "/";
    path = replace(signature.path, "\", "/");
    if startsWith(path, prefix)
        signature.path = extractAfter(path, strlength(prefix));
    end
end
information = dir(filename);
if numel(information) ~= 1 || information.isdir
    error("physio4all:MissingFile", "Expected one input file: %s", filename);
end
signature.bytes = information.bytes;
signature.modified = information.datenum;
end
