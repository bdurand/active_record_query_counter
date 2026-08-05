# frozen_string_literal: true

module ActiveRecordQueryCounter
  # Data structure for storing information about a query executed within a transaction.
  # Note that the start and end times are monotonic time and not wall clock time. Bind
  # parameter values are deliberately not stored since they can contain sensitive data.
  class QueryInfo
    attr_reader :sql, :name, :row_count, :start_time, :end_time, :gc_time, :cpu_time, :connection_time

    def initialize(sql:, name:, row_count:, start_time:, end_time:, gc_time: 0.0, cpu_time: 0.0, connection_time: 0.0)
      @sql = sql
      @name = name
      @row_count = row_count
      @start_time = start_time
      @end_time = end_time
      @gc_time = gc_time
      @cpu_time = cpu_time
      @connection_time = connection_time
    end

    # Return the wall clock time spent executing the query.
    #
    # @return [Float]
    def elapsed_time
      end_time - start_time
    end
  end
end
