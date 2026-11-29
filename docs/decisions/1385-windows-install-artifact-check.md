# 1385: Windows install artifact check

A missing package artifact showed as an opaque download-artifact error. The Windows job now lists
the run's artifacts first and names the missing one and the build job to look at, mirroring the
Linux job. The root cause of the missing artifact in the failing run was not verified.
