module main

import cli
import os

const duplicate_abbrev_probe = '--duplicate-abbrev-probe'

fn testsuite_begin() {
	if os.args.len != 3 || os.args[1] != duplicate_abbrev_probe {
		return
	}
	mut cmd := cli.Command{
		name:       'app'
		posix_mode: os.args[2] == 'posix'
		execute:    fn (cmd cli.Command) ! {
			file := cmd.flags.get_string('file')!
			println('parsed file: ${file}')
		}
	}
	cmd.add_flag(cli.Flag{ flag: .bool, name: 'force', abbrev: 'f' })
	cmd.add_flag(cli.Flag{ flag: .string, name: 'file', abbrev: 'f' })
	println('registered duplicate abbreviation')
	cmd.parse(['app', '-f', 'x.txt'])
	exit(0)
}

fn check_duplicate_abbrev(mode string) {
	result := os.exec([os.executable(), duplicate_abbrev_probe, mode])
	if result.exit_code != 1 {
		eprintln('${mode} probe: exit ${result.exit_code}, output: ${result.output}')
	}
	assert result.exit_code == 1
	assert result.output.replace('\r\n', '\n') == 'Flag with the abbreviation `f` already exists\n'
}

fn test_rejects_duplicate_nonempty_abbrev_before_parse_in_posix_mode() {
	check_duplicate_abbrev('posix')
}

fn test_rejects_duplicate_nonempty_abbrev_before_parse_in_legacy_mode() {
	check_duplicate_abbrev('legacy')
}

fn test_distinct_and_empty_abbrevs_parse_with_default_short_flags() {
	mut cmd := cli.Command{
		name:       'app'
		version:    '1.0.0'
		posix_mode: true
		execute:    fn (_cmd cli.Command) ! {}
	}
	cmd.add_flags([
		cli.Flag{ flag: .bool, name: 'force', abbrev: 'f' },
		cli.Flag{ flag: .string, name: 'file', abbrev: 'i' },
		cli.Flag{ flag: .string, name: 'source' },
		cli.Flag{ flag: .string, name: 'target' },
		cli.Flag{ flag: .bool, name: 'history', abbrev: 'h' },
		cli.Flag{ flag: .bool, name: 'verbose', abbrev: 'v' },
	])
	cmd.parse(['app', '-f', '-i', 'x.txt', '--source', 'in', '--target', 'out', '-h', '-v'])
	assert cmd.flags.get_bool('force')!
	assert cmd.flags.get_string('file')! == 'x.txt'
	assert cmd.flags.get_string('source')! == 'in'
	assert cmd.flags.get_string('target')! == 'out'
	assert cmd.flags.get_bool('history')!
	assert cmd.flags.get_bool('verbose')!
	assert !cmd.flags.get_bool('help')!
	assert !cmd.flags.get_bool('version')!
}

fn test_separate_command_levels_can_reuse_a_local_abbrev() {
	mut cmd := cli.Command{ name: 'app', posix_mode: true }
	cmd.add_flag(cli.Flag{ flag: .bool, name: 'force', abbrev: 'f' })
	mut child := cli.Command{
		name:    'run'
		execute: fn (cmd cli.Command) ! {
			assert cmd.flags.get_string('file')! == 'x.txt'
		}
	}
	child.add_flag(cli.Flag{ flag: .string, name: 'file', abbrev: 'f' })
	cmd.add_command(child)
	cmd.setup()
	cmd.parse(['app', '-f', 'run', '-f', 'x.txt'])
	assert cmd.flags.get_bool('force')!
}

struct Runs {
mut:
	count int
}

fn check_local_abbrev_shadows_global(posix_mode bool) {
	mut runs := &Runs{}
	mut cmd := cli.Command{ name: 'app', posix_mode: posix_mode }
	cmd.add_flag(cli.Flag{ flag: .bool, name: 'verbose', abbrev: 'v', global: true })
	mut child := cli.Command{
		name:    'run'
		execute: fn [mut runs] (cmd cli.Command) ! {
			runs.count++
			assert cmd.flags.get_string('value')! == 'x'
			assert cmd.flags.get_bool('verbose')!
		}
	}
	child.add_flag(cli.Flag{ flag: .string, name: 'value', abbrev: 'v' })
	cmd.add_command(child)
	cmd.setup()
	verbose := if posix_mode { '--verbose' } else { '-verbose' }
	cmd.parse(['app', 'run', '-v', 'x', verbose])
	assert runs.count == 1
}

fn test_local_abbrev_shadows_inherited_global_abbrev_in_posix_mode() {
	check_local_abbrev_shadows_global(true)
}

fn test_local_abbrev_shadows_inherited_global_abbrev_in_legacy_mode() {
	check_local_abbrev_shadows_global(false)
}
