#!/usr/bin/env python
#-*- coding:utf-8 -*-
##
## decide.py
##
##  Created on: Feb 19, 2026
##      Author: Alexey Ignatiev
##      E-mail: alexey.ignatiev@monash.edu
##

#
#==============================================================================
import getopt
from pysat.formula import CNF, IDPool
from pysat.solvers import Solver
import os
import re
import sys


#
#==============================================================================
def mapped_name(parts):
    """
        Converts one mapping line to a full variable name.
    """

    if len(parts) == 2:
        return parts[1]
    elif len(parts) == 3:
        return f'pkg_{parts[1]}_v{parts[2]}'
    else:
        raise ValueError('Malformed mapping line: {0}'.format(' '.join(parts)))


#
#==============================================================================
def read_input(filename):
    """
        Reads the input file and returns a list of clauses and a variable
        mapping (if one exists).
    """

    clauses, vmap = [], {}

    if filename == '-':
        lines = sys.stdin.read().splitlines()
    else:
        with open(filename, 'r') as fp:
            lines = fp.read().splitlines()

    # expected format:
    #   line 1: CNF expression
    #   blank line
    #   mapping lines: <alias> <full_name>
    #   or:            <alias> <package> <version>
    expr, blank = None, False

    for line in lines:
        if not line.strip():
            if expr is not None:
                blank = True
            continue

        if expr is None:
            expr = line.strip()
            continue

        if blank:
            parts = line.split()
            vmap[parts[0]] = mapped_name(parts)
        else:
            raise ValueError('Multiple non-empty lines found in input expression')

    if expr:
        clauses = [[l.strip() for l in cl.strip(' ()').split('|')] for cl in expr.split('&')]

    return clauses, vmap


#
#==============================================================================
def make_cnf(filename):
    """
        Converts a textual input CNF formula to DIMACS CNF format.
    """

    # we are going to save the result here
    res = CNF()
    res.pool = IDPool()

    # first, reading the input file
    clauses, vmap = read_input(filename)

    if clauses:
        # if there are any clauses
        # mapping from textual literals to DIMACS ids

        # collecting all variables in the formula
        variables = set()
        for cl in clauses:
            for lit in cl:
                var = lit.strip('~').strip()
                variables.add(vmap.get(var, var))

        # mapping them deterministically to DIMACS ids
        for var in sorted(variables):
            res.comments.append(f'c {var} {res.pool.id(var)}')

        # converting the clauses to DIMACS format
        for cl in clauses:
            # translating the clause
            newcl = []
            for lit in cl:
                var, neg = lit.strip('~').strip(), lit.count('~') % 2 == 1
                var = vmap.get(var, var)
                newcl.append(res.pool.id(var) * (-1 if neg else +1))

            # adding the new clause to the CNF formula
            res.append(newcl)

    return res


#
#==============================================================================
def print_installation(model, cnf):
    """
        Pretty-prints one satisfying final installation.
    """

    pat = re.compile(r'^pkg_([a-z][a-z0-9-]*)_v([1-9][0-9]*)$')
    installed = []

    for obj, vid in cnf.pool.obj2id.items():
        if model[vid - 1] != vid:
            continue
        m = pat.match(obj)
        if m:
            installed.append((m.group(1), int(m.group(2))))

    installed.sort()
    for pkg, ver in installed:
        print(f'  {pkg} {ver}')


#
#==============================================================================
def parse_options():
    """
        Parse command-line options.
    """

    try:
        opts, args = getopt.getopt(sys.argv[1:],
                                   'e:h:s:',
                                   ['enum=', 'help', 'solver='])
    except getopt.GetoptError as err:
        sys.stderr.write(str(err).capitalize() + '\n')
        usage()
        sys.exit(1)

    enum = 1
    solver = 'g3'

    for opt, arg in opts:
        if opt in ('-e', '--enum'):
            enum = str(arg)
            enum = int(enum) if enum != 'all' else -1
        elif opt in ('-h', '--help'):
            usage()
            sys.exit(0)
        elif opt in ('-s', '--solver'):
            solver = str(arg)
        else:
            assert False, 'Unhandled option: {0} {1}'.format(opt, arg)

    assert len(args) <= 1, 'At most one input file can be provided'
    assert enum == -1 or enum > 0, 'Invalid number of models to enumerate: {0}'.format(enum)

    # determining what input to read (from a file or from stdin)
    fname = args[0] if args and args[0] else '-'

    return enum, solver, fname


#
#==============================================================================
def usage():
    """
        Print usage message.
    """

    print('Usage:', os.path.basename(sys.argv[0]), '[options] [input-file.txt|-]')
    print('Options:')
    print('        -h, --help               Show this message')
    print('        -e, --enum=<int>         Number of models to compute')
    print('                                 Available values: [1 .. INT_MAX], all (default = 1)')
    print('        -s, --solver=<string>    SAT solver to use (default: g3)')
    print('                                 Available values: cd15, cd19, cd30, g3, g4, lgl, mcb, mcm, mpl, m22, mc, mgh (default = g3)')


# main block
#==============================================================================
if __name__ == '__main__':
    # parsing command-line options
    nof_models, solver, fname = parse_options()

    # converting to DIMACS
    cnf = make_cnf(fname)

    # getting a model if the formula is satisfiable
    if cnf:
        with Solver(name=solver, bootstrap_with=cnf) as sat:
            found = False
            for i, model in enumerate(sat.enum_models(), 1):
                found = True
                if i == 1:
                    print('SATISFIABLE')

                print('Final installation:')
                print_installation(model, cnf)

                if i == nof_models:
                    break

            if not found:
                print('UNSAT')
    else:
        print('SAT but empty formula')
        sys.exit(1)
