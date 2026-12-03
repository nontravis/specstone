import 'dart:io';

import 'package:specstone_core/src/doc_model/run_line.dart';
import 'package:specstone_core/src/release_version.dart';
import 'package:specstone_core/src/setup_migration/agent_targets.dart'
    show AgentFileInputs, StampRank, agentFileGroupsOf, stampRankOf;
import 'package:specstone_core/src/setup_migration/skill_agent_files.dart'
    show hasCheckedAgentFileDrift;
import 'package:specstone_core/src/templates/project_config.dart'
    show
        AgentFilesStampUnreadable,
        AgentFilesStampVersion,
        readAgentFileGroups,
        readAgentFilesVersion;

/// Returns the notice that names the fix, ending in its `run:` line, when the
/// agent files at [projectRoot] differ from what the binary writes, else null.
///
/// Judges the project root alone, with no code root and so no repository top,
/// and reads only `agent_files_version` and `agent_file_groups` from the
/// config; a group the config does not list is a cause for the line. A stamp
/// that does not read gives no line. [runningVersion] is the Version the line
/// names.
String? staleProjectLine(
  Directory projectRoot, {
  required String runningVersion,
}) {
  final stamp = readAgentFilesVersion(projectRoot);
  if (stamp is AgentFilesStampUnreadable) return null;
  final inputs = AgentFileInputs(
    projectRoot: projectRoot,
    cliVersion: runningVersion,
    codeRootFolders: const [],
    agentFileRoots: const [],
    agentFileGroups: agentFileGroupsOf(readAgentFileGroups(projectRoot)),
  );
  if (!hasCheckedAgentFileDrift(inputs)) return null;
  final version = switch (stamp) {
    AgentFilesStampVersion(:final version) => version,
    _ => null,
  };
  final running = ReleaseVersion.tryParse(runningVersion);
  final rank = version == null || running == null
      ? StampRank.below
      : stampRankOf(version, running, hasFileDrift: () => true);
  const lead = "specstone: this project's agent files";
  return switch (rank) {
    StampRank.above =>
      '$lead come from specstone $version, newer than this specstone '
          '$runningVersion\n${runLine('specstone upgrade')}',
    StampRank.equal =>
      '$lead differ from what specstone $runningVersion writes\n'
          '${runLine('specstone migrate')}',
    StampRank.below =>
      '$lead are older than specstone $runningVersion\n'
          '${runLine('specstone migrate')}',
  };
}
