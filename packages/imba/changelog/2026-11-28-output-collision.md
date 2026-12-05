A build now stops with an error when two bundles write one file with different contents, for example two service workers with the same file name. The error gives the path and the entry points of the two bundles. Before, the output of the bundle that the build merged last replaced the other output with no message. When the two outputs have the same contents, the build keeps the public output, as before.

The HMR client in the browser now also prints a build error that has no location. Before, such an error made the client throw.
