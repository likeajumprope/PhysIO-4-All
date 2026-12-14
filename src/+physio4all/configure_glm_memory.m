function restore = configure_glm_memory(runtime)
%CONFIGURE_GLM_MEMORY Temporarily apply SPM GLM memory preferences.
% Keep the returned onCleanup alive while estimating. Clearing it restores
% the calling session's defaults, including when estimation throws an error.
arguments
    runtime (1,1) struct
end
validateattributes(runtime.maxMemoryBytes, {'numeric'}, ...
    {'scalar','real','finite','positive','integer'});
validateattributes(runtime.residualsInMemory, {'logical'}, {'scalar'});
previousMax = spm_get_defaults('stats.maxmem');
previousResiduals = spm_get_defaults('stats.resmem');
restore = onCleanup(@() restoreDefaults(previousMax,previousResiduals));
spm_get_defaults('stats.maxmem',runtime.maxMemoryBytes);
spm_get_defaults('stats.resmem',runtime.residualsInMemory);
end

function restoreDefaults(maxMemoryBytes,residualsInMemory)
spm_get_defaults('stats.maxmem',maxMemoryBytes);
spm_get_defaults('stats.resmem',residualsInMemory);
end
