# frozen_string_literal: true

module ActiveRecordQueryCounter
  # Module to prepend to the connection adapter to inject the counting behavior.
  module ConnectionAdapterExtension
    # Connection adapter methods that establish, verify, or reconnect the underlying database
    # connection. When these run inside a query (for example when a stale connection is
    # re-established after an idle period or a database failover), the wall clock time they
    # consume is spent setting up the connection rather than executing the query. It is measured
    # separately so it can be subtracted from the reported query time.
    CONNECTION_SETUP_METHODS = %i[connect! reconnect! verify!].freeze

    class << self
      def inject(connection_class)
        unless connection_class.include?(InternalExecQuery)
          connection_class.prepend(InternalExecQuery)
        end

        unless connection_class.include?(ConnectionSetupExtension)
          connection_class.prepend(ConnectionSetupExtension)
        end
      end

      # Measure a query by wrapping its execution. In addition to the wall clock time, the GC
      # time, thread CPU time, and connection setup time spent while the query runs are captured
      # so that the time actually spent waiting on the database can be isolated from time lost to
      # garbage collection, Ruby VM work, and (re)establishing the database connection.
      #
      # @param sql [String] the SQL statement being executed
      # @param name [String, nil] the name of the query
      # @param binds [Array] the bind parameters
      # @param connection [Object, nil] the connection adapter the query is being executed on
      # @yield executes the query and returns its result
      # @return [Object] the result of the query
      def measure_query(sql, name, binds, connection = nil)
        gc_start = GC.total_time
        cpu_start = ActiveRecordQueryCounter.current_cpu_time
        previous_timer = ActiveRecordQueryCounter.start_connection_timer
        start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        begin
          result = yield
        ensure
          connection_time = ActiveRecordQueryCounter.stop_connection_timer(previous_timer)
        end
        if result.is_a?(ActiveRecord::Result)
          end_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
          cpu_time = ActiveRecordQueryCounter.current_cpu_time - cpu_start
          gc_time = (GC.total_time - gc_start) / 1_000_000_000.0
          ActiveRecordQueryCounter.add_query(sql, name, binds, result.length, start_time, end_time, gc_time, cpu_time, connection_time, connection: connection)
        end
        result
      end
    end

    module InternalExecQuery
      def internal_exec_query(sql, name = nil, binds = [], **kwargs)
        ConnectionAdapterExtension.measure_query(sql, name, binds, self) { super }
      end
    end

    # Module prepended to the connection adapter to measure the wall clock time spent
    # establishing, verifying, or reconnecting the database connection while a query is running
    # (see {CONNECTION_SETUP_METHODS}). The measured time is accumulated on the current query's
    # connection timer so it can be subtracted from the reported query time.
    module ConnectionSetupExtension
      def connect!(...)
        ActiveRecordQueryCounter.measure_connection_setup { super }
      end

      def reconnect!(...)
        ActiveRecordQueryCounter.measure_connection_setup { super }
      end

      def verify!(...)
        ActiveRecordQueryCounter.measure_connection_setup { super }
      end
    end
  end
end
