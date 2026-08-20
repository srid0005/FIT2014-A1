BEGIN {
  firstClause = 1;
  mode = "";
}

#------------------------------------------------------------
# Helper functions (do not remove)
#------------------------------------------------------------

# trim(s): remove leading and trailing whitespace from s.
function trim(s) {
  sub(/^[[:space:]]+/, "", s);
  sub(/[[:space:]]+$/, "", s);
  return s;
}

# valueAfterColon(): return the trimmed text after the first colon on
# the current input line $0.
function valueAfterColon(    pos) {
  pos = index($0, ":");
  return trim(substr($0, pos + 1));
}

# varName(pkg, ver): textual variable name for package pkg at version ver.
function varName(pkg, ver) {
  return "pkg_" pkg "_v" ver;
}

# emitClause(cl): print one CNF clause, adding " & " before it unless it
# is the first clause in the output.
function emitClause(cl) {
  if (firstClause == 0) printf(" & ");
  printf("(%s)", cl);
  firstClause = 0;
}

# resetCurrent(): clear the package-stanza information currently being
# accumulated.
function resetCurrent() {
  cur_pkg = "";
  cur_ver = "";
  cur_dep = "";
  cur_con = "";
}

# addVersion(pkg, ver): record that version ver exists for package pkg,
# and remember pkg in the package list if it has not appeared before.
function addVersion(pkg, ver) {
  if (!seen_ver[pkg, ver]) {
    seen_ver[pkg, ver] = 1;
    vcount[pkg]++;
    versions[pkg, vcount[pkg]] = ver;
  }
  if (!(pkg in seen_pkg)) {
    seen_pkg[pkg] = 1;
    pkgCount++;
    pkgList[pkgCount] = pkg;
  }
}

# finalizePackage(): if cur_pkg and cur_ver describe a complete package
# stanza, store its version/dependency/conflict information.
function finalizePackage(    key) {
  if (cur_pkg == "" || cur_ver == "") return;
  addVersion(cur_pkg, cur_ver);
  key = cur_pkg SUBSEP cur_ver;
  depends[key] = cur_dep;
  conflicts[key] = cur_con;
  resetCurrent();
}

# parseConstraint(constr): parse one atomic constraint of the form
# "p = k" or "p >= k" and store the result in the global variables
# constr_pkg, constr_op, and constr_ver.
function parseConstraint(constr,    tmp) {
  constr = trim(constr);
  gsub(/[[:space:]]+/, "", constr);
  if (index(constr, ">=") > 0) {
    split(constr, tmp, />=/);
    constr_pkg = tmp[1]; constr_op = ">="; constr_ver = tmp[2] + 0;
  }
  else {
    split(constr, tmp, /=/);
    constr_pkg = tmp[1]; constr_op = "="; constr_ver = tmp[2] + 0;
  }
}

# atLeastOneMatching(pkg, op, ver): build the disjunction of all version
# variables for package pkg that satisfy the constraint "pkg op ver".
# Example: if libc has versions 1,2,4 then atLeastOneMatching("libc",
# ">=", 2) returns "pkg_libc_v2 | pkg_libc_v4".
function atLeastOneMatching(pkg, op, ver,    i, v, cl) {
  cl = "";
  for (i = 1; i <= vcount[pkg]; i++) {
    v = versions[pkg, i];
    if ((op == "=" && v == ver) || (op == ">=" && v >= ver)) {
      if (cl != "") cl = cl " | ";
      cl = cl varName(pkg, v);
    }
  }
  return cl;
}

# dependencyGroupClause(group): group is a string such as
# "libc >= 2 | musl = 1".  This helper returns the disjunction of all
# version variables satisfying at least one of the alternatives in the
# group.
function dependencyGroupClause(group,    alts, n, i, constr, cl, part) {
  cl = "";
  n = split(group, alts, /\|/);
  for (i = 1; i <= n; i++) {
    constr = trim(alts[i]);
    if (constr == "") continue;
    parseConstraint(constr);
    part = atLeastOneMatching(constr_pkg, constr_op, constr_ver);
    if (part == "") continue;
    if (cl != "") cl = cl " | ";
    cl = cl part;
  }
  return cl;
}

# packageClause(pkg): disjunction of all version variables belonging to
# package pkg.
function packageClause(pkg,    i, cl) {
  cl = "";
  for (i = 1; i <= vcount[pkg]; i++) {
    if (cl != "") cl = cl " | ";
    cl = cl varName(pkg, versions[pkg, i]);
  }
  return cl;
}

#------------------------------------------------------------
# Blank lines end the current stanza.
#------------------------------------------------------------
/^ *$/ {
  if (mode == "package") finalizePackage();
  mode = "";
  next;
}

#------------------------------------------------------------
# Ignore full-line comments.
#------------------------------------------------------------
/^ *#/ {
  next;
}

#------------------------------------------------------------
# Package lines are provided.
#------------------------------------------------------------
/^ *package *: *[a-z][a-z0-9-]* *$/ {
  finalizePackage();
  mode = "package";
  cur_pkg = valueAfterColon();
  cur_ver = "";
  cur_dep = "";
  cur_con = "";
  next;
}

#------------------------------------------------------------
# Write a full-line regex for valid version lines.
#------------------------------------------------------------
#### {
  if (mode == "package") cur_ver = valueAfterColon() + 0;
  next;
}

#------------------------------------------------------------
# Depends lines are provided.
#------------------------------------------------------------
/(^ *depends *: *$)|(^ *depends *: *[a-z][a-z0-9-]* *(=|>=) *[1-9][0-9]*([ ]*\|[ ]*[a-z][a-z0-9-]* *(=|>=) *[1-9][0-9]*)*([ ]*[;,][ ]*[a-z][a-z0-9-]* *(=|>=) *[1-9][0-9]*([ ]*\|[ ]*[a-z][a-z0-9-]* *(=|>=) *[1-9][0-9]*)*)* *$)/ {
  if (mode == "package") cur_dep = valueAfterColon();
  next;
}

#------------------------------------------------------------
# Write one shared full-line regex for valid conflicts/install lines.
# It should accept both empty values and non-empty conjunctions of
# atomic constraints separated by , or ;.
# Put exactly the same pattern into prob2.txt.
#------------------------------------------------------------
#### {
  key = trim(substr($0, 1, index($0, ":") - 1));
  val = valueAfterColon();
  if (mode == "package" && key == "conflicts") cur_con = val;
  if (mode == "request" && key == "install") req_install = val;
  next;
}

#------------------------------------------------------------
# Request and remove lines are provided.
#------------------------------------------------------------
/^ *request *: *$/ {
  finalizePackage();
  mode = "request";
  next;
}

/^ *remove *: *([a-z][a-z0-9-]*([ ]*[;,][ ]*[a-z][a-z0-9-]*)*)? *$/ {
  if (mode == "request") req_remove = valueAfterColon();
  next;
}

END {
  finalizePackage();

  split(req_remove, rems, /[;,]/);
  for (i in rems) {
    p = trim(rems[i]);
    if (p != "") removed[p] = 1;
  }

  # (1) at most one version per package
  for (pi = 1; pi <= pkgCount; pi++) {
    p = pkgList[pi];
    for (i = 1; i <= vcount[p]; i++) {
      for (j = i + 1; j <= vcount[p]; j++) {
        emitClause("~" varName(p, versions[p, i]) " | ~" varName(p, versions[p, j]));
      }
    }
  }

  # (2) install request constraints
  split(req_install, insts, /[;,]/);
  for (i in insts) {
    constr = trim(insts[i]);
    if (constr == "") continue;
    parseConstraint(constr);
    ####
  }

  # (3) remove request package names
  for (p in removed) {
    for (i = 1; i <= vcount[p]; i++) {
      emitClause("~" varName(p, versions[p, i]));
    }
  }

  # (4) dependencies
  # Split by , or ; to get dependency groups.  Within each group,
  # dependencyGroupClause(group) handles the alternatives separated by |.
  for (pi = 1; pi <= pkgCount; pi++) {
    p = pkgList[pi];
    for (i = 1; i <= vcount[p]; i++) {
      v = versions[p, i];
      key = p SUBSEP v;
      if (depends[key] == "") continue;
      split(depends[key], ds, /[;,]/);
      for (di in ds) {
        group = trim(ds[di]);
        if (group == "") continue;
        ####
      }
    }
  }

  # (5) conflicts
  for (pi = 1; pi <= pkgCount; pi++) {
    p = pkgList[pi];
    for (i = 1; i <= vcount[p]; i++) {
      v = versions[p, i];
      key = p SUBSEP v;
      if (conflicts[key] == "") continue;
      split(conflicts[key], cs, /[;,]/);
      for (ci in cs) {
        constr = trim(cs[ci]);
        if (constr == "") continue;
        parseConstraint(constr);
        q = constr_pkg; op = constr_op; k = constr_ver;
        for (j = 1; j <= vcount[q]; j++) {
          w = versions[q, j];
          if ((op == "=" && w == k) || (op == ">=" && w >= k)) {
            emitClause("~" varName(p, v) " | ~" varName(q, w));
          }
        }
      }
    }
  }

  printf("\n");
}
