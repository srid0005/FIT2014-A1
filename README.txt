FIT2014 Assignment 1 Scaffold

Key files to submit:
- student-id
- prob1.txt
- prob2.txt
- prob2.awk
- prob3.pdf
- prob4.awk
- prob5.pdf

Helper:
- decide.py

For Problem 2:
- prob2.txt should contain your shared full-line awk regex for
  conflicts/install lines
- prob2.awk should contain your completed script

For Problem 4:
- start from your Problem 2 solution and add the wrapper needed to
  emit a Bash command invoking decide.py

CNF format accepted by decide.py:
- line 1: one-line CNF expression
- optional blank line
- optional alias mapping lines of the form:
  alias package_name version

Example mapping line:
  a libc 2
which means that alias a stands for pkg_libc_v2.
